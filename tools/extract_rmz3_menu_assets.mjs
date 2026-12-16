#!/usr/bin/env node

import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";

const PNG_SIGNATURE = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);

const decompRoot = path.resolve(process.argv[2] ?? process.env.RMZ3_SOURCE ?? "/tmp/rmz3-src");
const outputRoot = path.resolve(
  process.argv[3] ?? path.join(process.cwd(), "prototype/assets_local/rmz3_menu"),
);

const backgroundSpecs = [
  { name: "main", graphic: "menu_main", map: "020.bin", baseTile: 0, paletteBase: 2 },
  { name: "exskill", graphic: "menu_exskill", map: "021.bin", baseTile: 512, paletteBase: 9 },
  { name: "keyconfig", graphic: "menu_others", map: "022.bin", baseTile: 0, paletteBase: 2 },
  { name: "elf", graphic: "menu_elf", map: "023.bin", baseTile: 512, paletteBase: 9 },
];

const metaspriteSpecs = [
  { name: "chip_icon", canvas: [64, 64], pivot: [32, 32] },
  { name: "main_menu", canvas: [128, 32], pivot: [64, 8] },
  { name: "border", canvas: [64, 64], pivot: [32, 48] },
  { name: "exskill_icon", canvas: [32, 24], pivot: [0, 0] },
  { name: "elf_menu", canvas: [64, 32], pivot: [0, 8] },
  { name: "elf_menu_icon", canvas: [32, 32], pivot: [8, 9] },
];

const crcTable = new Uint32Array(256);
for (let index = 0; index < 256; index += 1) {
  let value = index;
  for (let bit = 0; bit < 8; bit += 1) {
    value = (value & 1) !== 0 ? 0xedb88320 ^ (value >>> 1) : value >>> 1;
  }
  crcTable[index] = value >>> 0;
}

function fail(message) {
  throw new Error(message);
}

function ensureFile(file) {
  if (!fs.existsSync(file) || !fs.statSync(file).isFile()) {
    fail(`Missing RMZ3 source file: ${file}`);
  }
}

function ensureDir(directory) {
  fs.mkdirSync(directory, { recursive: true });
}

function sha256(file) {
  return crypto.createHash("sha256").update(fs.readFileSync(file)).digest("hex");
}

function crc32(buffer) {
  let value = 0xffffffff;
  for (const byte of buffer) {
    value = crcTable[(value ^ byte) & 0xff] ^ (value >>> 8);
  }
  return (value ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
  const typeBuffer = Buffer.from(type, "ascii");
  const chunk = Buffer.alloc(12 + data.length);
  chunk.writeUInt32BE(data.length, 0);
  typeBuffer.copy(chunk, 4);
  data.copy(chunk, 8);
  chunk.writeUInt32BE(crc32(Buffer.concat([typeBuffer, data])), 8 + data.length);
  return chunk;
}

function encodeRgbaPng(image) {
  const { width, height, pixels } = image;
  if (pixels.length !== width * height * 4) {
    fail(`Invalid RGBA buffer for ${width}x${height}`);
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8;
  ihdr[9] = 6;
  const stride = width * 4;
  const scanlines = Buffer.alloc((stride + 1) * height);
  for (let y = 0; y < height; y += 1) {
    const row = y * (stride + 1);
    scanlines[row] = 0;
    pixels.copy(scanlines, row + 1, y * stride, (y + 1) * stride);
  }
  return Buffer.concat([
    PNG_SIGNATURE,
    pngChunk("IHDR", ihdr),
    pngChunk("IDAT", zlib.deflateSync(scanlines, { level: 9 })),
    pngChunk("IEND", Buffer.alloc(0)),
  ]);
}

function paeth(left, above, upperLeft) {
  const estimate = left + above - upperLeft;
  const leftDistance = Math.abs(estimate - left);
  const aboveDistance = Math.abs(estimate - above);
  const upperLeftDistance = Math.abs(estimate - upperLeft);
  if (leftDistance <= aboveDistance && leftDistance <= upperLeftDistance) return left;
  if (aboveDistance <= upperLeftDistance) return above;
  return upperLeft;
}

function decodeIndexedPng(file) {
  ensureFile(file);
  const input = fs.readFileSync(file);
  if (!input.subarray(0, 8).equals(PNG_SIGNATURE)) fail(`Not a PNG: ${file}`);
  let offset = 8;
  let header = null;
  let palette = null;
  let alpha = null;
  const idat = [];
  while (offset < input.length) {
    const length = input.readUInt32BE(offset);
    const type = input.toString("ascii", offset + 4, offset + 8);
    const data = input.subarray(offset + 8, offset + 8 + length);
    if (type === "IHDR") {
      header = {
        width: data.readUInt32BE(0),
        height: data.readUInt32BE(4),
        bitDepth: data[8],
        colorType: data[9],
        interlace: data[12],
      };
    } else if (type === "PLTE") {
      palette = [];
      for (let index = 0; index < data.length; index += 3) {
        palette.push([data[index], data[index + 1], data[index + 2]]);
      }
    } else if (type === "tRNS") {
      alpha = [...data];
    } else if (type === "IDAT") {
      idat.push(data);
    }
    offset += 12 + length;
    if (type === "IEND") break;
  }
  if (header === null || palette === null) fail(`Incomplete indexed PNG: ${file}`);
  if (header.colorType !== 3 || ![1, 2, 4, 8].includes(header.bitDepth) || header.interlace !== 0) {
    fail(`Unsupported PNG layout in ${file}`);
  }
  const packedStride = Math.ceil((header.width * header.bitDepth) / 8);
  const inflated = zlib.inflateSync(Buffer.concat(idat));
  const expected = (packedStride + 1) * header.height;
  if (inflated.length !== expected) fail(`Unexpected scanline size in ${file}`);
  const rows = Buffer.alloc(packedStride * header.height);
  const bytesPerPixel = 1;
  for (let y = 0; y < header.height; y += 1) {
    const inputRow = y * (packedStride + 1);
    const outputRow = y * packedStride;
    const filter = inflated[inputRow];
    for (let x = 0; x < packedStride; x += 1) {
      const raw = inflated[inputRow + 1 + x];
      const left = x >= bytesPerPixel ? rows[outputRow + x - bytesPerPixel] : 0;
      const above = y > 0 ? rows[outputRow - packedStride + x] : 0;
      const upperLeft = y > 0 && x >= bytesPerPixel
        ? rows[outputRow - packedStride + x - bytesPerPixel]
        : 0;
      let value;
      if (filter === 0) value = raw;
      else if (filter === 1) value = raw + left;
      else if (filter === 2) value = raw + above;
      else if (filter === 3) value = raw + Math.floor((left + above) / 2);
      else if (filter === 4) value = raw + paeth(left, above, upperLeft);
      else fail(`Unsupported PNG filter ${filter} in ${file}`);
      rows[outputRow + x] = value & 0xff;
    }
  }
  const indices = Buffer.alloc(header.width * header.height);
  const mask = (1 << header.bitDepth) - 1;
  for (let y = 0; y < header.height; y += 1) {
    for (let x = 0; x < header.width; x += 1) {
      const bitOffset = x * header.bitDepth;
      const packed = rows[y * packedStride + (bitOffset >>> 3)];
      const shift = 8 - header.bitDepth - (bitOffset & 7);
      indices[y * header.width + x] = (packed >>> shift) & mask;
    }
  }
  return { ...header, indices, palette, alpha: alpha ?? [] };
}

function parseJascPalette(file) {
  ensureFile(file);
  const lines = fs.readFileSync(file, "utf8").trim().split(/\r?\n/);
  if (lines[0] !== "JASC-PAL" || lines[1] !== "0100") fail(`Invalid JASC palette: ${file}`);
  const count = Number(lines[2]);
  const colors = lines.slice(3).map((line) => line.trim().split(/\s+/).map(Number));
  if (colors.length !== count || colors.some((color) => color.length !== 3)) {
    fail(`Invalid color count in ${file}`);
  }
  return colors;
}

function emptyImage(width, height) {
  return { width, height, pixels: Buffer.alloc(width * height * 4) };
}

function setPixel(image, x, y, rgba) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) return;
  const offset = (y * image.width + x) * 4;
  image.pixels[offset] = rgba[0];
  image.pixels[offset + 1] = rgba[1];
  image.pixels[offset + 2] = rgba[2];
  image.pixels[offset + 3] = rgba[3];
}

function getPixel(image, x, y) {
  const offset = (y * image.width + x) * 4;
  return image.pixels.subarray(offset, offset + 4);
}

function cropImage(image, x, y, width, height) {
  const result = emptyImage(width, height);
  for (let row = 0; row < height; row += 1) {
    const sourceOffset = ((y + row) * image.width + x) * 4;
    image.pixels.copy(result.pixels, row * width * 4, sourceOffset, sourceOffset + width * 4);
  }
  return result;
}

function writePng(file, image, outputFiles) {
  ensureDir(path.dirname(file));
  fs.writeFileSync(file, encodeRgbaPng(image));
  outputFiles.push({
    file: path.relative(outputRoot, file).split(path.sep).join("/"),
    width: image.width,
    height: image.height,
    sha256: sha256(file),
  });
}

function renderBackground(spec, outputFiles, sources) {
  const graphicFile = path.join(decompRoot, "graphics/bg", `${spec.graphic}.png`);
  const paletteFile = path.join(decompRoot, "graphics/bg", `${spec.graphic}.pal`);
  const mapFile = path.join(decompRoot, "data/bgmaps/menu", spec.map);
  const sheet = decodeIndexedPng(graphicFile);
  const palette = parseJascPalette(paletteFile);
  const tilemap = fs.readFileSync(mapFile);
  if (sheet.width % 8 !== 0 || sheet.height % 8 !== 0 || tilemap.length !== 32 * 20 * 2) {
    fail(`Unexpected background source geometry for ${spec.name}`);
  }
  const result = emptyImage(256, 160);
  const sheetTilesWide = sheet.width / 8;
  for (let mapY = 0; mapY < 20; mapY += 1) {
    for (let mapX = 0; mapX < 32; mapX += 1) {
      const entry = tilemap.readUInt16LE((mapY * 32 + mapX) * 2);
      const localTile = (entry & 0x03ff) - spec.baseTile;
      const localPalette = (entry >>> 12) - spec.paletteBase;
      const xFlip = (entry & 0x0400) !== 0;
      const yFlip = (entry & 0x0800) !== 0;
      if (localTile < 0 || localPalette < 0 || localPalette * 16 + 15 >= palette.length) {
        fail(`Out-of-range tilemap entry 0x${entry.toString(16)} for ${spec.name}`);
      }
      const tileX = (localTile % sheetTilesWide) * 8;
      const tileY = Math.floor(localTile / sheetTilesWide) * 8;
      if (tileY + 7 >= sheet.height) fail(`Out-of-range tile ${localTile} for ${spec.name}`);
      for (let pixelY = 0; pixelY < 8; pixelY += 1) {
        for (let pixelX = 0; pixelX < 8; pixelX += 1) {
          const sourceX = tileX + (xFlip ? 7 - pixelX : pixelX);
          const sourceY = tileY + (yFlip ? 7 - pixelY : pixelY);
          const colorIndex = sheet.indices[sourceY * sheet.width + sourceX];
          if (colorIndex === 0) continue;
          const color = palette[localPalette * 16 + colorIndex];
          setPixel(result, mapX * 8 + pixelX, mapY * 8 + pixelY, [...color, 255]);
        }
      }
    }
  }
  writePng(path.join(outputRoot, "backgrounds", `${spec.name}_tilemap_256x160.png`), result, outputFiles);
  writePng(
    path.join(outputRoot, "backgrounds", `${spec.name}_viewport_240x160.png`),
    cropImage(result, 0, 0, 240, 160),
    outputFiles,
  );
  for (const file of [graphicFile, paletteFile, mapFile]) {
    sources.push({ file: path.relative(decompRoot, file).split(path.sep).join("/"), sha256: sha256(file) });
  }
}

function indexedSheetToRgba(sheet) {
  const result = emptyImage(sheet.width, sheet.height);
  for (let offset = 0; offset < sheet.indices.length; offset += 1) {
    const index = sheet.indices[offset];
    if (index === 0) continue;
    const color = sheet.palette[index];
    setPixel(result, offset % sheet.width, Math.floor(offset / sheet.width), [...color, sheet.alpha[index] ?? 255]);
  }
  return result;
}

function renderMetaspriteFrame(sheet, frame, canvas, pivot) {
  const result = emptyImage(canvas[0], canvas[1]);
  const sourceTilesWide = sheet.width / 8;
  for (let spriteIndex = frame.subsprites.length - 1; spriteIndex >= 0; spriteIndex -= 1) {
    const sprite = frame.subsprites[spriteIndex];
    const width = Number(sprite.size[0]);
    const height = Number(sprite.size[1]);
    const object = emptyImage(width, height);
    const objectTilesWide = width / 8;
    const objectTilesHigh = height / 8;
    for (let tileY = 0; tileY < objectTilesHigh; tileY += 1) {
      for (let tileX = 0; tileX < objectTilesWide; tileX += 1) {
        const tile = Number(sprite.tileNum) + tileY * objectTilesWide + tileX;
        const sourceTileX = (tile % sourceTilesWide) * 8;
        const sourceTileY = Math.floor(tile / sourceTilesWide) * 8;
        if (sourceTileY + 7 >= sheet.height) fail(`Out-of-range metasprite tile ${tile}`);
        for (let pixelY = 0; pixelY < 8; pixelY += 1) {
          for (let pixelX = 0; pixelX < 8; pixelX += 1) {
            const color = getPixel(sheet, sourceTileX + pixelX, sourceTileY + pixelY);
            if (color[3] === 0) continue;
            setPixel(object, tileX * 8 + pixelX, tileY * 8 + pixelY, color);
          }
        }
      }
    }
    for (let y = 0; y < height; y += 1) {
      for (let x = 0; x < width; x += 1) {
        const sourceX = sprite.xflip ? width - 1 - x : x;
        const sourceY = sprite.yflip ? height - 1 - y : y;
        const color = getPixel(object, sourceX, sourceY);
        if (color[3] === 0) continue;
        setPixel(result, pivot[0] + Number(sprite.x) + x, pivot[1] + Number(sprite.y) + y, color);
      }
    }
  }
  return result;
}

function frameBounds(frame) {
  let minX = Infinity;
  let minY = Infinity;
  let maxX = -Infinity;
  let maxY = -Infinity;
  for (const sprite of frame.subsprites) {
    minX = Math.min(minX, Number(sprite.x));
    minY = Math.min(minY, Number(sprite.y));
    maxX = Math.max(maxX, Number(sprite.x) + Number(sprite.size[0]));
    maxY = Math.max(maxY, Number(sprite.y) + Number(sprite.size[1]));
  }
  return [minX, minY, maxX, maxY];
}

function renderMetaspriteSet(spec, outputFiles, sources) {
  const directory = path.join(decompRoot, "sprites/static/menu", spec.name);
  const sheetFile = path.join(directory, "sheet.png");
  const metadataFile = path.join(directory, "metasprite.json");
  const sequenceFile = path.join(directory, "sequence.json");
  const indexedSheet = decodeIndexedPng(sheetFile);
  const sheet = indexedSheetToRgba(indexedSheet);
  const metadata = JSON.parse(fs.readFileSync(metadataFile, "utf8"));
  const sequence = JSON.parse(fs.readFileSync(sequenceFile, "utf8"));
  const frames = [];
  for (let index = 0; index < metadata.data.length; index += 1) {
    const image = renderMetaspriteFrame(sheet, metadata.data[index], spec.canvas, spec.pivot);
    const file = path.join(outputRoot, "metasprites", spec.name, `frame_${String(index).padStart(2, "0")}.png`);
    writePng(file, image, outputFiles);
    frames.push({ index, file: path.relative(outputRoot, file).split(path.sep).join("/"), bounds: frameBounds(metadata.data[index]) });
  }
  for (const file of [sheetFile, metadataFile, sequenceFile]) {
    sources.push({ file: path.relative(decompRoot, file).split(path.sep).join("/"), sha256: sha256(file) });
  }
  return {
    name: spec.name,
    frameCount: metadata.data.length,
    canvas: spec.canvas,
    pivot: spec.pivot,
    frames,
    motions: sequence.data,
  };
}

function renderSemanticAssets(chipSet, outputFiles) {
  const sourceDirectory = path.join(outputRoot, "metasprites/chip_icon");
  const weapons = ["buster", "saber", "rod", "shield"];
  for (let index = 0; index < weapons.length; index += 1) {
    const source = decodeRgbaPng(path.join(sourceDirectory, `frame_${String(index).padStart(2, "0")}.png`));
    writePng(
      path.join(outputRoot, "weapons", `${weapons[index]}.png`),
      cropImage(source, chipSet.pivot[0], chipSet.pivot[1], 16, 16),
      outputFiles,
    );
  }
  const cursorDirectory = path.join(outputRoot, "cursors");
  const aliases = [
    ["small_00.png", 10], ["small_01.png", 11], ["small_02.png", 12],
    ["large_00.png", 26], ["large_01.png", 27], ["large_02.png", 25],
  ];
  for (const [name, frame] of aliases) {
    const source = decodeRgbaPng(path.join(sourceDirectory, `frame_${String(frame).padStart(2, "0")}.png`));
    writePng(name.startsWith("small") || name.startsWith("large") ? path.join(cursorDirectory, name) : name, source, outputFiles);
  }
}

function decodeRgbaPng(file) {
  ensureFile(file);
  const input = fs.readFileSync(file);
  let offset = 8;
  let width = 0;
  let height = 0;
  const idat = [];
  while (offset < input.length) {
    const length = input.readUInt32BE(offset);
    const type = input.toString("ascii", offset + 4, offset + 8);
    const data = input.subarray(offset + 8, offset + 8 + length);
    if (type === "IHDR") {
      width = data.readUInt32BE(0);
      height = data.readUInt32BE(4);
      if (data[8] !== 8 || data[9] !== 6 || data[12] !== 0) fail(`Unsupported RGBA PNG: ${file}`);
    } else if (type === "IDAT") idat.push(data);
    offset += 12 + length;
    if (type === "IEND") break;
  }
  const stride = width * 4;
  const raw = zlib.inflateSync(Buffer.concat(idat));
  const pixels = Buffer.alloc(stride * height);
  for (let y = 0; y < height; y += 1) {
    if (raw[y * (stride + 1)] !== 0) fail(`Generated PNG used an unexpected filter: ${file}`);
    raw.copy(pixels, y * stride, y * (stride + 1) + 1, (y + 1) * (stride + 1));
  }
  return { width, height, pixels };
}

function writeReadme() {
  const text = `# RMZ3 menu research assets\n\n` +
    `Generated by \`tools/extract_rmz3_menu_assets.mjs\` from the RMZ3 decompilation source tree.\n\n` +
    `- \`backgrounds/*_tilemap_256x160.png\`: the complete 32x20 GBA text-background map.\n` +
    `- \`backgrounds/*_viewport_240x160.png\`: the left 240x160 gameplay viewport.\n` +
    `- \`weapons/*.png\`: tight 16x16 Buster, Saber, Recoil Rod, and Shield icons.\n` +
    `- \`cursors/*.png\`: 64x64 OAM canvases; draw at \`entity_position - (32, 32)\`.\n` +
    `- \`metasprites/*\`: fixed-canvas OAM frames. Canvas pivots and original 60 Hz motion durations are in \`manifest.json\`.\n\n` +
    `Palette index 0 is transparent on GBA BG/OBJ layers. The background PNGs therefore retain transparent holes used by runtime text, status tiles, and sprites. Composite them over the menu backdrop instead of replacing alpha with the source PNG's green/yellow key color. Use nearest filtering and integer coordinates.\n`;
  fs.writeFileSync(path.join(outputRoot, "README.md"), text);
}

function main() {
  ensureDir(outputRoot);
  const outputFiles = [];
  const sources = [];
  for (const spec of backgroundSpecs) renderBackground(spec, outputFiles, sources);
  const metasprites = metaspriteSpecs.map((spec) => renderMetaspriteSet(spec, outputFiles, sources));
  const chipSet = metasprites.find((set) => set.name === "chip_icon");
  renderSemanticAssets(chipSet, outputFiles);
  writeReadme();
  const manifest = {
    format: 1,
    source: "RMZ3 decompilation menu assets",
    render: {
      logicHz: 60,
      viewport: [240, 160],
      tilemap: [256, 160],
      transparency: "palette index 0",
      filtering: "nearest",
    },
    semantics: {
      weaponFrames: { buster: 0, saber: 1, rod: 2, shield: 3 },
      smallCursor: { pivot: [32, 32], frames: [10, 11, 12, 11], durations: [6, 6, 6, 6] },
      largeCursor: { pivot: [32, 32], frames: [26, 27, 26, 25], durations: [6, 6, 6, 6] },
      mainMenuLabels: {
        main: { idleMotion: 0, selectedMotion: 1 },
        sub: { idleMotion: 2, selectedMotion: 3 },
        subtank: { idleMotion: 10, selectedMotion: 11 },
        head: { idleMotion: 4, selectedMotion: 5 },
        body: { idleMotion: 6, selectedMotion: 7 },
        foot: { idleMotion: 8, selectedMotion: 9 },
        escape: { idleMotion: 12, selectedMotion: 13 },
      },
    },
    metasprites,
    sources: sources.sort((left, right) => left.file.localeCompare(right.file)),
    outputs: outputFiles.sort((left, right) => left.file.localeCompare(right.file)),
  };
  fs.writeFileSync(path.join(outputRoot, "manifest.json"), `${JSON.stringify(manifest, null, 2)}\n`);
  console.log(`Exported ${outputFiles.length} RMZ3 menu PNGs to ${outputRoot}`);
}

main();
