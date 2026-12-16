#!/usr/bin/env node

import fs from "node:fs";
import path from "node:path";
import process from "node:process";

const SOURCE_COMMIT = "2a28700e0a74edd9578737c3b3435ced9d074045";

function ensure(condition, message) {
  if (!condition) throw new Error(message);
}

function slash(value) {
  return value.split(path.sep).join("/");
}

function walk(root, predicate, result = []) {
  if (!fs.existsSync(root)) return result;
  for (const entry of fs.readdirSync(root, { withFileTypes: true })) {
    const absolute = path.join(root, entry.name);
    if (entry.isDirectory()) walk(absolute, predicate, result);
    else if (entry.isFile() && predicate(absolute)) result.push(absolute);
  }
  return result.sort();
}

function readJson(file) {
  return JSON.parse(fs.readFileSync(file, "utf8"));
}

function copyDirectory(source, destination) {
  fs.cpSync(source, destination, {
    recursive: true,
    filter: (entry) => path.basename(entry) !== ".gitignore",
  });
}

function makeActorEntries(root, kind) {
  const entries = [];
  for (const sequenceFile of walk(root, (file) => path.basename(file) === "sequence.json")) {
    const directory = path.dirname(sequenceFile);
    const metaspriteFile = path.join(directory, "metasprite.json");
    if (!fs.existsSync(metaspriteFile)) continue;
    const sequence = readJson(sequenceFile);
    const metasprite = readJson(metaspriteFile);
    const pngs = walk(directory, (file) => file.endsWith(".png"))
      .filter((file) => path.dirname(file) === directory || path.dirname(path.dirname(file)) === directory)
      .map((file) => slash(path.relative(root, file)));
    entries.push({
      kind,
      source_directory: slash(path.relative(root, directory)) || ".",
      sequence_label: String(sequence.label ?? ""),
      metasprite_label: String(metasprite.label ?? ""),
      frame_count: Array.isArray(metasprite.data) ? metasprite.data.length : 0,
      submotion_count: Array.isArray(sequence.data) ? sequence.data.length : 0,
      sheets: pngs,
    });
  }
  return entries.sort((left, right) => left.source_directory.localeCompare(right.source_directory));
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

function makePaletteIndexZeroTransparent(file) {
  const png = fs.readFileSync(file);
  ensure(png.subarray(0, 8).toString("hex") === "89504e470d0a1a0a", `Not a PNG: ${file}`);
  const output = [png.subarray(0, 8)];
  let offset = 8;
  let converted = false;
  while (offset < png.length) {
    const length = png.readUInt32BE(offset);
    const type = png.subarray(offset + 4, offset + 8).toString("ascii");
    const end = offset + 12 + length;
    ensure(end <= png.length, `Truncated PNG chunk in ${file}`);
    if (type !== "tRNS") output.push(png.subarray(offset, end));
    if (type === "PLTE") {
      const palette = png.subarray(offset + 8, offset + 8 + length);
      if (palette.length >= 3 && palette[0] === 0 && palette[1] === 255 && palette[2] === 0) {
        output.push(pngChunk("tRNS", Buffer.from([0])));
        converted = true;
      }
    }
    offset = end;
  }
  if (converted) fs.writeFileSync(file, Buffer.concat(output));
  return converted;
}

function processTilesetTransparency(tilesetRoot) {
  const pngs = walk(tilesetRoot, (file) => file.endsWith(".png"));
  const converted = pngs.filter(makePaletteIndexZeroTransparent);
  return { pngs, converted };
}

function publish(stagingRoot, outputRoot) {
  const backupRoot = `${outputRoot}.backup-${process.pid}`;
  if (fs.existsSync(backupRoot)) fs.rmSync(backupRoot, { recursive: true, force: true });
  if (fs.existsSync(outputRoot)) fs.renameSync(outputRoot, backupRoot);
  try {
    fs.renameSync(stagingRoot, outputRoot);
    fs.rmSync(backupRoot, { recursive: true, force: true });
  } catch (error) {
    if (!fs.existsSync(outputRoot) && fs.existsSync(backupRoot)) fs.renameSync(backupRoot, outputRoot);
    throw error;
  }
}

function main() {
  const sourceRoot = path.resolve(process.argv[2] ?? "/tmp/rmz3-src");
  const outputRoot = path.resolve(process.argv[3] ?? "prototype/assets_local/rmz3_world");
  const required = ["data/tilesets", "data/bgmaps", "data/stage", "sprites/dynamic", "sprites/static"];
  for (const relative of required) ensure(fs.existsSync(path.join(sourceRoot, relative)), `Missing ${relative}`);

  const parent = path.dirname(outputRoot);
  fs.mkdirSync(parent, { recursive: true });
  const stagingRoot = fs.mkdtempSync(path.join(parent, `.${path.basename(outputRoot)}.staging-`));
  try {
    const backgrounds = path.join(stagingRoot, "backgrounds");
    const actors = path.join(stagingRoot, "actors");
    copyDirectory(path.join(sourceRoot, "data/tilesets"), path.join(backgrounds, "tilesets"));
    copyDirectory(path.join(sourceRoot, "data/bgmaps"), path.join(backgrounds, "bgmaps"));
    copyDirectory(path.join(sourceRoot, "data/stage"), path.join(backgrounds, "stages"));

    const dynamicRoot = path.join(actors, "dynamic");
    fs.mkdirSync(dynamicRoot, { recursive: true });
    for (const entry of fs.readdirSync(path.join(sourceRoot, "sprites/dynamic"), { withFileTypes: true })) {
      if (!entry.isDirectory() || entry.name === "zero" || entry.name === "weapon") continue;
      copyDirectory(
        path.join(sourceRoot, "sprites/dynamic", entry.name),
        path.join(dynamicRoot, entry.name),
      );
    }
    copyDirectory(path.join(sourceRoot, "sprites/static"), path.join(actors, "static"));

    const tilesets = processTilesetTransparency(path.join(backgrounds, "tilesets"));
    const dynamicEntries = makeActorEntries(dynamicRoot, "dynamic");
    const staticEntries = makeActorEntries(path.join(actors, "static"), "static");
    const stageDirectories = fs.readdirSync(path.join(backgrounds, "stages"), { withFileTypes: true })
      .filter((entry) => entry.isDirectory())
      .map((entry) => entry.name)
      .sort();
    const catalog = {
      schema: "rmz3-world-source-library/v1",
      source: {
        project: "mmzret/rmz3",
        commit: SOURCE_COMMIT,
      },
      backgrounds: {
        tileset_png_count: tilesets.pngs.length,
        transparent_tileset_png_count: tilesets.converted.length,
        palette_count: walk(path.join(backgrounds, "tilesets"), (file) => file.endsWith(".pal")).length,
        stages: stageDirectories,
        stage_binary_count: walk(path.join(backgrounds, "stages"), (file) => file.endsWith(".bin")).length,
        bgmap_binary_count: walk(path.join(backgrounds, "bgmaps"), (file) => file.endsWith(".bin")).length,
        bgmap_preview_count: walk(path.join(backgrounds, "bgmaps"), (file) => file.endsWith(".png")).length,
        transparency: "Tileset color #00ff00 converted to alpha 0",
      },
      actors: {
        dynamic_definition_count: dynamicEntries.length,
        static_definition_count: staticEntries.length,
        definitions: [...dynamicEntries, ...staticEntries],
      },
    };
    fs.writeFileSync(path.join(stagingRoot, "catalog.json"), `${JSON.stringify(catalog, null, 2)}\n`);
    const readme = `# RMZ3 世界素材源库\n\n` +
      `此目录补充 Zero 角色库以外的关卡、敌人、Boss、机关、NPC 与场景特效素材。来源固定到 mmzret/rmz3 commit \`${SOURCE_COMMIT}\`。\n\n` +
      `## 背景\n\n` +
      `- \`backgrounds/tilesets/\`：关卡图块 PNG、调色板与 header；PNG 的亮绿色透明键已经转换为 alpha。\n` +
      `- \`backgrounds/stages/\`：18 个关卡的 screen、metatile 与 metatile_attr 二进制数据。\n` +
      `- \`backgrounds/bgmaps/\`：远景/前景 tilemap 二进制与工程已有的预览 PNG。\n\n` +
      `图块 PNG 可由 Godot 直接导入，但 \`.bin\` 仍需按 RMZ3 的 screen -> metatile -> 8x8 tile 层级转换为 TileSet/TileMap。\n\n` +
      `## 敌人与场景对象\n\n` +
      `- \`actors/dynamic/\`：除 Zero 和玩家武器外的动态 Boss、NPC、门及其投射物。\n` +
      `- \`actors/static/\`：普通敌人、Boss 附属对象、机关、道具和场景特效。\n` +
      `- 每个定义保留 \`sheet.png\`、\`metasprite.json\` 和 \`sequence.json\`；它们是合成动画 Resource 的源数据，不是碰撞箱或 AI 数据。\n\n` +
      `完整数量和每个定义的帧数、submotion 数量见 \`catalog.json\`。下一层 Godot 动画库应把 OAM 部件合成为统一锚点帧，并把 sequence 命令转换为 \`RmzSpriteMotion\`。敌人碰撞箱、伤害、AI 与出生配置需要另外从 \`src/enemy\`、\`src/boss\` 和各关卡 \`spawn.c\` 提取。\n`;
    fs.writeFileSync(path.join(stagingRoot, "README.md"), readme);

    ensure(catalog.backgrounds.tileset_png_count > 0, "No tilesets were collected");
    ensure(catalog.actors.dynamic_definition_count > 0, "No dynamic actors were collected");
    ensure(catalog.actors.static_definition_count > 0, "No static actors were collected");
    publish(stagingRoot, outputRoot);
    console.log(
      `Collected ${catalog.backgrounds.tileset_png_count} tilesets and ` +
      `${catalog.actors.dynamic_definition_count + catalog.actors.static_definition_count} actor definitions`,
    );
  } catch (error) {
    fs.rmSync(stagingRoot, { recursive: true, force: true });
    throw error;
  }
}

main();
