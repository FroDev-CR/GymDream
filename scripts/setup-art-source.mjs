// Installs only the selected open-licensed art from assets/_packs into the
// Godot project. The original archives stay ignored; see game/assets/CREDITS.md.
// Usage: node scripts/setup-art-source.mjs
import { execFileSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const packs = join(root, "assets", "_packs");
const out = join(root, "game", "assets");

const plans = [
  {
    archive: "WoodFloor051_1K-JPG.zip",
    entries: ["Color", "NormalGL"].map((n) => [`WoodFloor051_1K-JPG_${n}.jpg`, `floors/WoodFloor051_1K-JPG_${n}.jpg`])
  },
  {
    archive: "Rubber004_1K-JPG.zip",
    entries: ["Color", "NormalGL"].map((n) => [`Rubber004_1K-JPG_${n}.jpg`, `floors/Rubber004_1K-JPG_${n}.jpg`])
  },
  {
    archive: "VNB Low Poly Gym Set.zip",
    entries: [
      ...["Treadmill_1_Main", "Exercise_Bike", "Stationary_Rowing_Machine", "Stationary_Rowing_Machine_Seat",
        "Flat_Bench", "Weight_Stand_1", "Dumbbells_1", "Exercise_Bike_Seat"].map((n) => [`FBX/${n}.fbx`, `models/vnb/${n}.fbx`]),
      ...["base_textures", "palette1"].map((n) => [`Textures/${n}.png`, `models/vnb/${n}.png`]),
      ["ReadMe.txt", "licenses/vnb-gym-readme.txt"]
    ]
  }
];

// Single files downloaded as they are (no archive).
const files = [
  ["JToastie_Vending_Machine.glb", "models/vending/vending_machine.glb"],
  ...["casual", "beach", "hoodie", "punk", "woman-a"].map((n) =>
    [`quaternius-modular/${n}.glb`, `models/quaternius/${n}.glb`])
];

let copied = 0;
for (const [sourceName, targetName] of files) {
  const source = join(packs, sourceName);
  if (!existsSync(source)) throw new Error(`Falta el archivo: ${source}`);
  const target = join(out, targetName);
  mkdirSync(dirname(target), { recursive: true });
  cpSync(source, target);
  copied++;
}
for (const plan of plans) {
  const archive = join(packs, plan.archive);
  if (!existsSync(archive)) throw new Error(`Falta el pack: ${archive}`);
  const temporary = mkdtempSync(join(tmpdir(), "gym-art-"));
  try {
    execFileSync("tar", ["-xf", archive, "-C", temporary], { stdio: "inherit" });
    for (const [sourceName, targetName] of plan.entries) {
      const source = join(temporary, sourceName);
      if (!existsSync(source)) throw new Error(`No está en ${plan.archive}: ${sourceName}`);
      const target = join(out, targetName);
      mkdirSync(dirname(target), { recursive: true });
      cpSync(source, target);
      copied++;
    }
  } finally {
    rmSync(temporary, { recursive: true, force: true });
  }
}
console.log(`Instalados ${copied} archivos usados en ${out}`);
