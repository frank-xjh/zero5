#!/usr/bin/env node

import { createHash } from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import zlib from "node:zlib";

const BASE = 0x08000000;
const EXPECTED_SHA1 = "ff7a801776dc76e6d8c7ef73a6660ae732934a3f";
// Dynamic motion 63 is the Omega Zero boss, not the playable Zero state table.
const ZERO_MOTION_COUNT = 63;
const TABLES = {
  metasprite: 0x083a0ae0,
  sequence: 0x083b54fc,
  graphic: 0x083b8c8c,
};
const PALETTE_TABLES = {
  standard: 0x0835e074,
  shadow: 0x0835e194,
  shadow_dash: 0x0835e2b4,
};
const COLOR_NAMES = [
  "neutral",
  "light",
  "absorber",
  "thunder",
  "flame",
  "ice",
  "proto",
  "ultimate",
  "omega",
];
const CANVAS = { width: 96, height: 96, pivot: { x: 50, y: 72 } };
const SPRITE_SIZES = [
  [8, 8],
  [16, 16],
  [32, 32],
  [64, 64],
  [16, 8],
  [32, 8],
  [32, 16],
  [64, 32],
  [8, 16],
  [8, 32],
  [16, 32],
  [32, 64],
];

function usage() {
  console.error(
    "Usage: node tools/extract_rmz3_zero_assets.mjs <clean-japanese-rom.gba> <rmz3-source> [output-directory]",
  );
}

function sha(algorithm, data) {
  return createHash(algorithm).update(data).digest("hex");
}

function hex(value, digits = 8) {
  return `0x${value.toString(16).toUpperCase().padStart(digits, "0")}`;
}

function ensure(condition, message) {
  if (!condition) throw new Error(message);
}

function readText(file) {
  return fs.readFileSync(file, "utf8");
}

function writeJson(file, value) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, `${JSON.stringify(value, null, 2)}\n`);
}

function createStagingDirectory(outputRoot) {
  const parent = path.dirname(outputRoot);
  fs.mkdirSync(parent, { recursive: true });
  return fs.mkdtempSync(path.join(parent, `.${path.basename(outputRoot)}.staging-`));
}

function listRelativeFiles(root, current = root, result = []) {
  for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
    const absolute = path.join(current, entry.name);
    if (entry.isDirectory()) listRelativeFiles(root, absolute, result);
    else if (entry.isFile()) result.push(path.relative(root, absolute).split(path.sep).join("/"));
    else throw new Error(`Unexpected non-file output entry: ${absolute}`);
  }
  return result.sort();
}

function validateGeneratedOutput(outputRoot, manifest, palettes) {
  const expectedFiles = new Set(["README.md", "manifest.json", "palettes/palettes.json"]);
  const requireOutputFile = (relative) => {
    ensure(!expectedFiles.has(relative), `Duplicate output file in manifest: ${relative}`);
    expectedFiles.add(relative);
    const absolute = path.join(outputRoot, ...relative.split("/"));
    ensure(fs.existsSync(absolute) && fs.statSync(absolute).isFile(), `Missing generated file: ${relative}`);
    return absolute;
  };

  ensure(manifest.motions.length === ZERO_MOTION_COUNT, "Generated manifest has the wrong motion count");
  ensure(manifest.verification.failures.length === 0, "Generated manifest contains verification failures");
  ensure(
    manifest.verification.metaspriteMatches === ZERO_MOTION_COUNT
      && manifest.verification.sequenceMatches === ZERO_MOTION_COUNT,
    "Generated manifest did not verify every motion",
  );

  for (const familyName of Object.keys(palettes.families)) {
    for (const variant of palettes.families[familyName].variants) {
      requireOutputFile(`palettes/${familyName}_${variant.name}.gpl`);
    }
  }
  for (const motion of manifest.motions) {
    for (const relative of Object.values(motion.metadata)) {
      const metadata = JSON.parse(readText(requireOutputFile(relative)));
      ensure(metadata.id === motion.id && Array.isArray(metadata.data), `Invalid generated metadata: ${relative}`);
    }
    for (const sheet of motion.sheets) {
      const bytes = fs.readFileSync(requireOutputFile(sheet.file));
      ensure(sha("sha256", bytes) === sheet.extractedPngSha256, `Generated sheet hash mismatch: ${sheet.file}`);
    }
    for (const frame of motion.frames) {
      const bytes = fs.readFileSync(requireOutputFile(frame.file));
      ensure(sha("sha256", bytes) === frame.sha256, `Generated frame hash mismatch: ${frame.file}`);
    }
  }

  const writtenManifest = JSON.parse(readText(path.join(outputRoot, "manifest.json")));
  ensure(sameJson(writtenManifest, manifest), "Written manifest does not match the completed extraction");
  ensure(
    sameJson(JSON.parse(readText(path.join(outputRoot, "palettes", "palettes.json"))), palettes),
    "Written palette metadata does not match the completed extraction",
  );
  const actualFiles = listRelativeFiles(outputRoot);
  const declaredFiles = [...expectedFiles].sort();
  ensure(sameJson(actualFiles, declaredFiles), "Staged output contains undeclared or missing files");
}

function publishStagedDirectory(stagingRoot, outputRoot) {
  const backupRoot = `${outputRoot}.backup-${process.pid}-${Date.now()}`;
  let movedExistingOutput = false;
  if (fs.existsSync(outputRoot)) {
    ensure(fs.statSync(outputRoot).isDirectory(), `Output path is not a directory: ${outputRoot}`);
    fs.renameSync(outputRoot, backupRoot);
    movedExistingOutput = true;
  }
  try {
    fs.renameSync(stagingRoot, outputRoot);
  } catch (publishError) {
    if (movedExistingOutput) {
      try {
        fs.renameSync(backupRoot, outputRoot);
      } catch (restoreError) {
        publishError.message += `; original output remains at ${backupRoot}; restore failed: ${restoreError.message}`;
        publishError.preserveStaging = true;
      }
    }
    throw publishError;
  }
  if (movedExistingOutput) {
    try {
      fs.rmSync(backupRoot, { recursive: true, force: true });
    } catch (cleanupError) {
      console.warn(`Published output, but could not remove backup ${backupRoot}: ${cleanupError.message}`);
    }
  }
}

function walkFiles(root, fileName, result = []) {
  for (const entry of fs.readdirSync(root, { withFileTypes: true })) {
    const absolute = path.join(root, entry.name);
    if (entry.isDirectory()) walkFiles(absolute, fileName, result);
    else if (entry.name === fileName) result.push(absolute);
  }
  return result;
}

function parseAsmTable(source, label, directive) {
  const marker = `${label}:`;
  const start = source.indexOf(marker);
  ensure(start >= 0, `Missing assembly table ${label}`);
  const bodyStart = start + marker.length;
  const include = source.indexOf(".include", bodyStart);
  ensure(include >= 0, `Cannot find end of assembly table ${label}`);
  const body = source.slice(bodyStart, include);
  const values = [];
  const expression = directive === "word"
    ? /^\s*\.word\s+([A-Za-z0-9_]+)/gm
    : /^\s*\.4byte\s+([A-Za-z0-9_]+)-\./gm;
  for (const match of body.matchAll(expression)) values.push(match[1]);
  ensure(values.length >= ZERO_MOTION_COUNT, `${label} has only ${values.length} entries`);
  return values;
}

function buildSourceIndex(dynamicZeroRoot) {
  const metasprites = new Map();
  const sequences = new Map();
  for (const file of walkFiles(dynamicZeroRoot, "metasprite.json")) {
    const json = JSON.parse(readText(file));
    ensure(json.label, `Missing label in ${file}`);
    metasprites.set(json.label, { file, directory: path.dirname(file), json });
  }
  for (const file of walkFiles(dynamicZeroRoot, "sequence.json")) {
    const json = JSON.parse(readText(file));
    ensure(json.label, `Missing label in ${file}`);
    sequences.set(json.label, { file, directory: path.dirname(file), json });
  }
  return { metasprites, sequences };
}

function normalizeMetasprites(value) {
  return value.map((frame) => ({
    sheetIdx: Number(frame.sheetIdx),
    subsprites: frame.subsprites.map((sprite) => ({
      tileNum: Number(sprite.tileNum),
      xflip: Boolean(sprite.xflip),
      yflip: Boolean(sprite.yflip),
      size: [Number(sprite.size[0]), Number(sprite.size[1])],
      x: Number(sprite.x),
      y: Number(sprite.y),
    })),
  }));
}

function normalizeSequences(value) {
  return value.map((sequence) => sequence.map((command) => ({
    frameIdx: Number(command.frameIdx),
    duration: Number(command.duration),
  })));
}

function sameJson(left, right) {
  return JSON.stringify(left) === JSON.stringify(right);
}

function makeRomReader(buffer) {
  function offset(address, byteLength = 1) {
    const result = address - BASE;
    ensure(
      result >= 0 && result + byteLength <= buffer.length,
      `ROM address out of range: ${hex(address)}`,
    );
    return result;
  }
  return {
    u8(address) {
      return buffer.readUInt8(offset(address));
    },
    i8(address) {
      return buffer.readInt8(offset(address));
    },
    u16(address) {
      return buffer.readUInt16LE(offset(address, 2));
    },
    u32(address) {
      return buffer.readUInt32LE(offset(address, 4));
    },
    i32(address) {
      return buffer.readInt32LE(offset(address, 4));
    },
    bytes(address, byteLength) {
      const start = offset(address, byteLength);
      return buffer.subarray(start, start + byteLength);
    },
  };
}

function parseMetasprites(rom, motionId) {
  const pointerAddress = TABLES.metasprite + motionId * 4;
  const start = rom.u32(pointerAddress);
  const byteLength = rom.u16(start);
  ensure(byteLength > 0 && byteLength % 4 === 0, `Invalid metasprite header at ${hex(start)}`);
  const frameCount = byteLength / 4;
  ensure(frameCount <= 255, `Implausible metasprite frame count ${frameCount} at ${hex(start)}`);
  const frames = [];
  for (let frameIndex = 0; frameIndex < frameCount; frameIndex += 1) {
    const header = start + frameIndex * 4;
    const dataOffset = rom.u16(header);
    const subspriteCount = rom.u8(header + 2);
    const sheetIdx = rom.u8(header + 3);
    const subsprites = [];
    for (let index = 0; index < subspriteCount; index += 1) {
      const address = start + dataOffset + index * 4;
      const props = rom.u16(address);
      const sizeIndex = (props >>> 12) & 0xf;
      ensure(SPRITE_SIZES[sizeIndex], `Unknown GBA OBJ size ${sizeIndex} at ${hex(address)}`);
      subsprites.push({
        tileNum: props & 0x3ff,
        xflip: Boolean(props & 0x400),
        yflip: Boolean(props & 0x800),
        size: [...SPRITE_SIZES[sizeIndex]],
        x: rom.i8(address + 2),
        y: rom.i8(address + 3),
      });
    }
    frames.push({ sheetIdx, subsprites });
  }
  return { pointerAddress, start, frames };
}

function parseSequences(rom, motionId) {
  const pointerAddress = TABLES.sequence + motionId * 4;
  const start = rom.u32(pointerAddress);
  const first = rom.u32(start);
  ensure(first >= start && (first - start) % 4 === 0, `Invalid sequence table at ${hex(start)}`);
  const sequenceCount = (first - start) / 4;
  ensure(sequenceCount > 0 && sequenceCount <= 64, `Invalid sequence count ${sequenceCount} at ${hex(start)}`);
  const sequences = [];
  for (let index = 0; index < sequenceCount; index += 1) {
    const sequenceStart = rom.u32(start + index * 4);
    const commands = [];
    for (let commandIndex = 0; commandIndex < 1024; commandIndex += 1) {
      const commandAddress = sequenceStart + commandIndex * 2;
      const command = {
        frameIdx: rom.u8(commandAddress),
        duration: rom.u8(commandAddress + 1),
      };
      commands.push(command);
      if (command.duration === 254 || command.duration === 255) break;
    }
    ensure(
      commands.at(-1).duration >= 254,
      `Unterminated animation sequence at ${hex(sequenceStart)}`,
    );
    sequences.push(commands);
  }
  return { pointerAddress, start, sequences };
}

function decompressGbaLz77(input) {
  ensure(input.length >= 4 && input[0] === 0x10, "Invalid GBA LZ77 stream");
  const outputSize = input[1] | (input[2] << 8) | (input[3] << 16);
  const output = Buffer.alloc(outputSize);
  let source = 4;
  let destination = 0;
  while (destination < outputSize) {
    ensure(source < input.length, "Truncated GBA LZ77 stream");
    const flags = input[source++];
    for (let bit = 7; bit >= 0 && destination < outputSize; bit -= 1) {
      if ((flags & (1 << bit)) === 0) {
        ensure(source < input.length, "Truncated GBA LZ77 literal");
        output[destination++] = input[source++];
        continue;
      }
      ensure(source + 1 < input.length, "Truncated GBA LZ77 back-reference");
      const first = input[source++];
      const second = input[source++];
      const length = (first >>> 4) + 3;
      const distance = ((first & 0xf) << 8) + second + 1;
      ensure(distance <= destination, "Invalid GBA LZ77 back-reference");
      for (let count = 0; count < length && destination < outputSize; count += 1) {
        output[destination] = output[destination - distance];
        destination += 1;
      }
    }
  }
  return output;
}

function parseGraphic(rom, motionId, sheetIndex) {
  const tableEntry = TABLES.graphic + motionId * 4;
  const headerStart = tableEntry + rom.i32(tableEntry);
  const header = headerStart + sheetIndex * 12;
  const source = header + rom.i32(header);
  const sizeAndTile = rom.u32(header + 4);
  const storedSize = sizeAndTile & 0x3fffff;
  const props = rom.u16(header + 10);
  ensure(storedSize > 0, `Empty graphic for motion ${motionId}, sheet ${sheetIndex}`);
  ensure((props & (1 << 5)) !== 0, `Expected 4bpp graphic at ${hex(header)}`);
  ensure((props & (1 << 12)) === 0, `RLU graphics are not supported at ${hex(header)}`);
  const stored = rom.bytes(source, storedSize);
  const decoded = props & (1 << 1) ? decompressGbaLz77(stored) : Buffer.from(stored);
  ensure(decoded.length % 32 === 0, `4bpp graphic is not tile aligned at ${hex(source)}`);
  return {
    tableEntry,
    headerStart,
    header,
    source,
    storedSize,
    decodedSize: decoded.length,
    tileId: sizeAndTile >>> 22,
    rowSize: rom.u16(header + 8),
    props,
    compressed: Boolean(props & (1 << 1)),
    stored,
    decoded,
  };
}

function parsePngDimensions(file) {
  const png = fs.readFileSync(file);
  const signature = "89504e470d0a1a0a";
  ensure(png.subarray(0, 8).toString("hex") === signature, `Not a PNG: ${file}`);
  ensure(png.subarray(12, 16).toString("ascii") === "IHDR", `Missing PNG IHDR: ${file}`);
  return { width: png.readUInt32BE(16), height: png.readUInt32BE(20), bytes: png };
}

function readPalettes(rom) {
  const families = {};
  for (const [family, address] of Object.entries(PALETTE_TABLES)) {
    const variants = [];
    for (let variant = 0; variant < COLOR_NAMES.length; variant += 1) {
      const colors = [];
      for (let index = 0; index < 16; index += 1) {
        const rgb555 = rom.u16(address + (variant * 16 + index) * 2);
        const r5 = rgb555 & 0x1f;
        const g5 = (rgb555 >>> 5) & 0x1f;
        const b5 = (rgb555 >>> 10) & 0x1f;
        colors.push({
          index,
          rgb555: hex(rgb555, 4),
          // Match RMZ3's reference PNG conversion exactly: floor(channel * 255 / 31).
          rgba: [Math.floor(r5 * 255 / 31), Math.floor(g5 * 255 / 31), Math.floor(b5 * 255 / 31), index === 0 ? 0 : 255],
        });
      }
      variants.push({ id: variant, name: COLOR_NAMES[variant], colors });
    }
    families[family] = { address: hex(address), variants };
  }
  return { transparentIndex: 0, families };
}

function tilePixelIndex(graphic, tileIndex, x, y) {
  const address = tileIndex * 32 + y * 4 + (x >>> 1);
  ensure(address < graphic.decoded.length, `Tile ${tileIndex} exceeds decoded graphic data`);
  const packed = graphic.decoded[address];
  return x & 1 ? packed >>> 4 : packed & 0xf;
}

function decodeSheet(graphic, width, height, palette) {
  ensure(width % 8 === 0 && height % 8 === 0, "Sheet dimensions must be tile aligned");
  ensure(
    width * height >= graphic.decoded.length * 2,
    `Sheet ${width}x${height} cannot contain ${graphic.decoded.length} decoded 4bpp bytes from ${hex(graphic.source)}`,
  );
  const rgba = Buffer.alloc(width * height * 4);
  const transparent = palette[0].rgba;
  for (let pixel = 0; pixel < width * height; pixel += 1) {
    const output = pixel * 4;
    rgba[output] = transparent[0];
    rgba[output + 1] = transparent[1];
    rgba[output + 2] = transparent[2];
    rgba[output + 3] = transparent[3];
  }
  const tilesWide = width / 8;
  const tileCount = graphic.decoded.length / 32;
  for (let tile = 0; tile < tileCount; tile += 1) {
    const tileX = (tile % tilesWide) * 8;
    const tileY = Math.floor(tile / tilesWide) * 8;
    for (let y = 0; y < 8; y += 1) {
      for (let x = 0; x < 8; x += 1) {
        const paletteIndex = tilePixelIndex(graphic, tile, x, y);
        const color = palette[paletteIndex].rgba;
        const output = ((tileY + y) * width + tileX + x) * 4;
        rgba[output] = color[0];
        rgba[output + 1] = color[1];
        rgba[output + 2] = color[2];
        rgba[output + 3] = color[3];
      }
    }
  }
  return rgba;
}

function renderMetasprite(frame, graphics, palette) {
  const rgba = Buffer.alloc(CANVAS.width * CANVAS.height * 4);
  const graphic = graphics.get(frame.sheetIdx);
  ensure(graphic, `Missing decoded sheet ${frame.sheetIdx}`);
  for (let spriteIndex = frame.subsprites.length - 1; spriteIndex >= 0; spriteIndex -= 1) {
    const sprite = frame.subsprites[spriteIndex];
    const [width, height] = sprite.size;
    const objectTilesWide = width / 8;
    for (let outputY = 0; outputY < height; outputY += 1) {
      const sourceY = sprite.yflip ? height - 1 - outputY : outputY;
      for (let outputX = 0; outputX < width; outputX += 1) {
        const sourceX = sprite.xflip ? width - 1 - outputX : outputX;
        const tileX = Math.floor(sourceX / 8);
        const tileY = Math.floor(sourceY / 8);
        const tile = sprite.tileNum + tileY * objectTilesWide + tileX;
        const paletteIndex = tilePixelIndex(graphic, tile, sourceX & 7, sourceY & 7);
        if (paletteIndex === 0) continue;
        const destinationX = CANVAS.pivot.x + sprite.x + outputX;
        const destinationY = CANVAS.pivot.y + sprite.y + outputY;
        if (destinationX < 0 || destinationX >= CANVAS.width || destinationY < 0 || destinationY >= CANVAS.height) continue;
        const color = palette[paletteIndex].rgba;
        const output = (destinationY * CANVAS.width + destinationX) * 4;
        rgba[output] = color[0];
        rgba[output + 1] = color[1];
        rgba[output + 2] = color[2];
        rgba[output + 3] = 255;
      }
    }
  }
  return rgba;
}

const CRC_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let index = 0; index < 256; index += 1) {
    let value = index;
    for (let bit = 0; bit < 8; bit += 1) value = value & 1 ? 0xedb88320 ^ (value >>> 1) : value >>> 1;
    table[index] = value >>> 0;
  }
  return table;
})();

function crc32(data) {
  let crc = 0xffffffff;
  for (const value of data) crc = CRC_TABLE[(crc ^ value) & 0xff] ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
  const name = Buffer.from(type, "ascii");
  const length = Buffer.alloc(4);
  length.writeUInt32BE(data.length);
  const checksum = Buffer.alloc(4);
  checksum.writeUInt32BE(crc32(Buffer.concat([name, data])));
  return Buffer.concat([length, name, data, checksum]);
}

function encodePng(width, height, rgba) {
  ensure(rgba.length === width * height * 4, "RGBA buffer size mismatch");
  const header = Buffer.alloc(13);
  header.writeUInt32BE(width, 0);
  header.writeUInt32BE(height, 4);
  header[8] = 8;
  header[9] = 6;
  const scanlines = Buffer.alloc(height * (width * 4 + 1));
  for (let y = 0; y < height; y += 1) {
    const row = y * (width * 4 + 1);
    scanlines[row] = 0;
    rgba.copy(scanlines, row + 1, y * width * 4, (y + 1) * width * 4);
  }
  return Buffer.concat([
    Buffer.from("89504e470d0a1a0a", "hex"),
    pngChunk("IHDR", header),
    pngChunk("IDAT", zlib.deflateSync(scanlines, { level: 9 })),
    pngChunk("IEND", Buffer.alloc(0)),
  ]);
}

function writePng(file, width, height, rgba) {
  const png = encodePng(width, height, rgba);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, png);
  return png;
}

function safeMotionName(relativeDirectory) {
  return relativeDirectory.split(path.sep).join("__").replace(/[^A-Za-z0-9_.-]/g, "_");
}

function writePaletteOutputs(outputRoot, palettes) {
  writeJson(path.join(outputRoot, "palettes", "palettes.json"), palettes);
  for (const [familyName, family] of Object.entries(palettes.families)) {
    for (const variant of family.variants) {
      const lines = [
        "GIMP Palette",
        `Name: RMZ3 Zero ${familyName} ${variant.name}`,
        "Columns: 8",
        "# Index 0 is the transparent color key.",
      ];
      for (const color of variant.colors) {
        const [r, g, b] = color.rgba;
        lines.push(`${String(r).padStart(3)} ${String(g).padStart(3)} ${String(b).padStart(3)} index_${String(color.index).padStart(2, "0")}`);
      }
      const file = path.join(outputRoot, "palettes", `${familyName}_${variant.name}.gpl`);
      fs.writeFileSync(file, `${lines.join("\n")}\n`);
    }
  }
}

let pendingStagingRoot = "";

function main() {
  const [romArgument, sourceArgument, outputArgument] = process.argv.slice(2);
  if (!romArgument || !sourceArgument) {
    usage();
    process.exitCode = 2;
    return;
  }

  const romPath = path.resolve(romArgument);
  const sourceRoot = path.resolve(sourceArgument);
  const outputRoot = path.resolve(outputArgument ?? "assets_local/rmz3_rom_extract");
  const dynamicZeroRoot = path.join(sourceRoot, "sprites", "dynamic", "zero");
  const animationAsmPath = path.join(sourceRoot, "src", "data", "animation", "sprite_dynamic.s");
  const graphicAsmPath = path.join(sourceRoot, "src", "data", "graphic_table", "sprite_dynamic.s");
  ensure(fs.statSync(romPath).isFile(), `ROM does not exist: ${romPath}`);
  ensure(fs.statSync(dynamicZeroRoot).isDirectory(), `RMZ3 source tree is incomplete: ${sourceRoot}`);

  const romBuffer = fs.readFileSync(romPath);
  const romSha1 = sha("sha1", romBuffer);
  ensure(romSha1 === EXPECTED_SHA1, `Unsupported ROM SHA-1 ${romSha1}; expected ${EXPECTED_SHA1}`);
  const title = romBuffer.subarray(0xa0, 0xac).toString("ascii").replace(/\0+$/, "");
  const gameCode = romBuffer.subarray(0xac, 0xb0).toString("ascii");
  const revision = romBuffer[0xbc];
  ensure(title === "ROCKMANZERO3", `Unexpected ROM title ${JSON.stringify(title)}`);
  ensure(gameCode === "BZ3J" && revision === 0, `Expected BZ3J revision 0, got ${gameCode} revision ${revision}`);

  const sourceExpectedSha1 = readText(path.join(sourceRoot, "rmz3.sha1")).trim().split(/\s+/)[0];
  ensure(sourceExpectedSha1 === EXPECTED_SHA1, "RMZ3 source tree targets a different baserom");
  const animationAsm = readText(animationAsmPath);
  const graphicAsm = readText(graphicAsmPath);
  const metaSymbols = parseAsmTable(animationAsm, "gDynamicMotionMetaspriteTable", "word");
  const sequenceSymbols = parseAsmTable(animationAsm, "gDynamicMotionCmdTable", "word");
  const graphicSymbols = parseAsmTable(graphicAsm, "gDynamicMotionGraphicOffsets", "relative");
  const sourceIndex = buildSourceIndex(dynamicZeroRoot);
  const rom = makeRomReader(romBuffer);
  const palettes = readPalettes(rom);
  const neutralPalette = palettes.families.standard.variants[0].colors;

  const stagingRoot = createStagingDirectory(outputRoot);
  pendingStagingRoot = stagingRoot;
  writePaletteOutputs(stagingRoot, palettes);
  const manifest = {
    schemaVersion: 1,
    generatedAt: new Date().toISOString(),
    rom: {
      fileName: path.basename(romPath),
      byteLength: romBuffer.length,
      title,
      gameCode,
      revision,
      sha1: romSha1,
      sha256: sha("sha256", romBuffer),
      copiedIntoOutput: false,
    },
    rmz3Source: {
      rootUsedForExtraction: sourceRoot,
      expectedBaseromSha1: sourceExpectedSha1,
      animationTableSource: path.relative(sourceRoot, animationAsmPath),
      graphicTableSource: path.relative(sourceRoot, graphicAsmPath),
    },
    tables: Object.fromEntries(Object.entries(TABLES).map(([name, address]) => [name, hex(address)])),
    palettes: Object.fromEntries(Object.entries(PALETTE_TABLES).map(([name, address]) => [name, hex(address)])),
    canvas: CANVAS,
    coordinateRule: "destination = actor_pivot + signed_OAM_offset; no per-frame bottom normalization",
    motions: [],
    verification: {
      expectedMotionCount: ZERO_MOTION_COUNT,
      metaspriteMatches: 0,
      sequenceMatches: 0,
      failures: [],
    },
  };

  for (let motionId = 0; motionId < ZERO_MOTION_COUNT; motionId += 1) {
    const metaSymbol = metaSymbols[motionId];
    const sequenceSymbol = sequenceSymbols[motionId];
    const graphicSymbol = graphicSymbols[motionId];
    const sourceMeta = sourceIndex.metasprites.get(metaSymbol);
    const sourceSequence = sourceIndex.sequences.get(sequenceSymbol);
    ensure(sourceMeta, `No source metasprite JSON for motion ${motionId}: ${metaSymbol}`);
    ensure(sourceSequence, `No source sequence JSON for motion ${motionId}: ${sequenceSymbol}`);
    ensure(sourceMeta.directory === sourceSequence.directory, `Mismatched source directories for motion ${motionId}`);

    const relativeDirectory = path.relative(path.join(sourceRoot, "sprites", "dynamic"), sourceMeta.directory);
    const slug = `${String(motionId).padStart(3, "0")}_${safeMotionName(relativeDirectory)}`;
    const parsedMeta = parseMetasprites(rom, motionId);
    const parsedSequence = parseSequences(rom, motionId);
    const normalizedMeta = normalizeMetasprites(parsedMeta.frames);
    const normalizedSourceMeta = normalizeMetasprites(sourceMeta.json.data);
    const normalizedSequence = normalizeSequences(parsedSequence.sequences);
    const normalizedSourceSequence = normalizeSequences(sourceSequence.json.data);
    const metaMatches = sameJson(normalizedMeta, normalizedSourceMeta);
    const sequenceMatches = sameJson(normalizedSequence, normalizedSourceSequence);
    if (metaMatches) manifest.verification.metaspriteMatches += 1;
    else manifest.verification.failures.push({ motionId, kind: "metasprite", symbol: metaSymbol });
    if (sequenceMatches) manifest.verification.sequenceMatches += 1;
    else manifest.verification.failures.push({ motionId, kind: "sequence", symbol: sequenceSymbol });

    const metadataMetaFile = path.join("metadata", `${slug}_metasprite.json`);
    const metadataSequenceFile = path.join("metadata", `${slug}_sequence.json`);
    writeJson(path.join(stagingRoot, metadataMetaFile), { id: motionId, label: metaSymbol, data: normalizedMeta });
    writeJson(path.join(stagingRoot, metadataSequenceFile), { id: motionId, label: sequenceSymbol, data: normalizedSequence });

    const graphics = new Map();
    const sheetRecords = [];
    const sheetIndices = [...new Set(normalizedMeta.map((frame) => frame.sheetIdx))].sort((a, b) => a - b);
    for (const sheetIndex of sheetIndices) {
      const graphic = parseGraphic(rom, motionId, sheetIndex);
      const sourcePngPath = path.join(sourceMeta.directory, "sheet", `${sheetIndex}.png`);
      ensure(fs.existsSync(sourcePngPath), `Missing RMZ3 sheet PNG ${sourcePngPath}`);
      const sourcePng = parsePngDimensions(sourcePngPath);
      const rgba = decodeSheet(graphic, sourcePng.width, sourcePng.height, neutralPalette);
      graphics.set(sheetIndex, { ...graphic, width: sourcePng.width, height: sourcePng.height });
      const sheetFile = path.join("sheets", slug, `sheet_${String(sheetIndex).padStart(3, "0")}.png`);
      const png = writePng(path.join(stagingRoot, sheetFile), sourcePng.width, sourcePng.height, rgba);
      sheetRecords.push({
        index: sheetIndex,
        headerAddress: hex(graphic.header),
        sourceAddress: hex(graphic.source),
        storedSize: graphic.storedSize,
        decodedSize: graphic.decodedSize,
        compressed: graphic.compressed,
        props: hex(graphic.props, 4),
        dimensions: [sourcePng.width, sourcePng.height],
        romGraphicSha256: sha("sha256", graphic.decoded),
        sourcePngSha256: sha("sha256", sourcePng.bytes),
        extractedPngSha256: sha("sha256", png),
        file: sheetFile.split(path.sep).join("/"),
      });
    }

    const frameRecords = [];
    for (let frameIndex = 0; frameIndex < normalizedMeta.length; frameIndex += 1) {
      const frame = normalizedMeta[frameIndex];
      const rgba = renderMetasprite(frame, graphics, neutralPalette);
      const frameFile = path.join("frames", slug, `frame_${String(frameIndex).padStart(3, "0")}.png`);
      const png = writePng(path.join(stagingRoot, frameFile), CANVAS.width, CANVAS.height, rgba);
      frameRecords.push({
        index: frameIndex,
        sheetIndex: frame.sheetIdx,
        subspriteCount: frame.subsprites.length,
        sha256: sha("sha256", png),
        file: frameFile.split(path.sep).join("/"),
      });
    }

    manifest.motions.push({
      id: motionId,
      relativeDirectory: relativeDirectory.split(path.sep).join("/"),
      symbols: { metasprite: metaSymbol, sequence: sequenceSymbol, graphic: graphicSymbol },
      addresses: {
        metasprite: hex(parsedMeta.start),
        sequence: hex(parsedSequence.start),
        graphicHeader: hex(graphics.values().next().value.headerStart),
      },
      verification: { metaspriteMatchesSourceJson: metaMatches, sequenceMatchesSourceJson: sequenceMatches },
      frameCount: normalizedMeta.length,
      sequenceCount: normalizedSequence.length,
      metadata: {
        metasprite: metadataMetaFile.split(path.sep).join("/"),
        sequence: metadataSequenceFile.split(path.sep).join("/"),
      },
      sheets: sheetRecords,
      frames: frameRecords,
    });
  }

  ensure(manifest.verification.failures.length === 0, `ROM/source verification failed: ${JSON.stringify(manifest.verification.failures)}`);
  const readme = `# RMZ3 Zero ROM extract\n\n` +
    `This directory was generated from a read-only clean Japanese BZ3J Rev.00 ROM.\n` +
    `The ROM itself is not copied here. Its required SHA-1 is ${EXPECTED_SHA1}.\n\n` +
    `- frames/: complete 96x96 body metasprites for playable Zero dynamic motion IDs 0-62\n` +
    `- sheets/: decoded 4bpp tile sheets using Zero's neutral palette\n` +
    `- metadata/: metasprite OAM records and animation command sequences\n` +
    `- palettes/: all nine standard, shadow and dash-shadow palette variants\n` +
    `- manifest.json: ROM addresses, hashes, counts and source verification results\n\n` +
    `Generation is staged beside this directory. The manifest, declared file set and PNG hashes are verified before the completed directory replaces the previous output.\n\n` +
    `The actor pivot is (${CANVAS.pivot.x}, ${CANVAS.pivot.y}). Preserve the signed OAM offsets; do not align frames by their visible bottom edge.\n`;
  fs.writeFileSync(path.join(stagingRoot, "README.md"), readme);
  writeJson(path.join(stagingRoot, "manifest.json"), manifest);
  validateGeneratedOutput(stagingRoot, manifest, palettes);
  publishStagedDirectory(stagingRoot, outputRoot);
  pendingStagingRoot = "";
  console.log(`Verified ${ZERO_MOTION_COUNT} Zero motion IDs against RMZ3 source JSON.`);
  console.log(`Extracted ${manifest.motions.reduce((sum, motion) => sum + motion.frames.length, 0)} metasprite frames to ${outputRoot}.`);
  console.log(`Manifest: ${path.join(outputRoot, "manifest.json")}`);
}

try {
  main();
} catch (error) {
  if (pendingStagingRoot && !error.preserveStaging) {
    try {
      fs.rmSync(pendingStagingRoot, { recursive: true, force: true });
    } catch (cleanupError) {
      console.warn(`Could not remove incomplete staging directory ${pendingStagingRoot}: ${cleanupError.message}`);
    }
  }
  console.error(`RMZ3 extraction failed: ${error.message}`);
  process.exitCode = 1;
}
