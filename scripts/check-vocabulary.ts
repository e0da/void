import { existsSync, readdirSync, readFileSync } from "node:fs";
import { dirname, join, relative, resolve, sep } from "node:path";
import ts from "typescript";

type Registry = {
  resources: Record<string, { plural: string; commands: Record<string, unknown> }>;
};

const registry = (await Bun.stdin.json()) as Registry;
const application = resolve("game/application");
const resources = new Map<string, Map<string, string>>();
const collectionNames = new Set<string>();
const errors: string[] = [];

function pascalCase(word: string): string {
  return word.split("-").map((part) => part.charAt(0).toUpperCase() + part.slice(1)).join("");
}

for (const [resource, entry] of Object.entries(registry.resources)) {
  if (collectionNames.has(entry.plural)) {
    errors.push(`Vocabulary: duplicate collection name "${entry.plural}"`);
  }

  collectionNames.add(entry.plural);
  resources.set(resource, new Map(
    Object.keys(entry.commands).map((verb) => [
      verb, verb.charAt(0) + pascalCase(verb).slice(1),
    ]),
  ));
}

function* files(directory: string): Generator<string> {
  if (!existsSync(directory)) return;
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    const path = join(directory, entry.name);
    if (entry.isDirectory()) yield* files(path);
    if (entry.isFile() && /\.(?:[cm]?ts|[cm]?js)$/.test(path)) yield path;
  }
}

function operation(path: string): { directory: string; name: string; private: boolean } | undefined {
  const [resource, file, ...parts] = relative(application, path).split(sep);
  if (!resource || !file) return;
  const verb = file.replace(/\.ts$/, "");
  const name = resources.get(resource)?.get(verb);
  if (!name) return;
  return {
    directory: join(application, resource, verb),
    name,
    private: parts.length > 0 && !(parts.length === 1 && parts[0] === "index.ts"),
  };
}

const operationDirectories = new Set<string>();

for (const path of files(application)) {
  const [area, file] = relative(application, path).split(sep);
  if (area === "ports" || area === "projections") continue;
  const owner = operation(path);
  if (!area || !file || !owner) {
    errors.push(`${relative(".", path)}: expected a registered resource and command verb`);
    continue;
  }
  operationDirectories.add(owner.directory);
}

for (const directory of operationDirectories) {
  const flat = directory + ".ts";
  const nested = join(directory, "index.ts");
  if (existsSync(directory) && !existsSync(nested)) {
    errors.push(`${relative(".", directory)}: operation directory requires index.ts`);
  }
  if (existsSync(flat) && existsSync(nested)) {
    errors.push(`${relative(".", directory)}: choose a flat file or directory entry`);
  }
}

const compilerOptions: ts.CompilerOptions = {
  allowJs: true,
  module: ts.ModuleKind.ESNext,
  moduleResolution: ts.ModuleResolutionKind.Bundler,
};
const paths = [...files("game"), ...files("src")].map((path) => resolve(path));
const program = ts.createProgram(paths, compilerOptions);
const checker = program.getTypeChecker();

for (const path of paths) {
  const source = program.getSourceFile(path);
  if (!source) continue;
  const owner = operation(path);
  if (owner && !owner.private) {
    const symbol = checker.getSymbolAtLocation(source);
    const names = symbol ? checker.getExportsOfModule(symbol).map((entry) => entry.name) : [];
    if (names.length !== 1 || names[0] !== owner.name) {
      errors.push(`${relative(".", path)}: export exactly "${owner.name}" from the operation entry`);
    }
  }

  for (const { fileName } of ts.preProcessFile(source.text, true, true).importedFiles) {
    const target = ts.resolveModuleName(fileName, path, compilerOptions, ts.sys).resolvedModule;
    if (!target) continue;
    const imported = operation(resolve(target.resolvedFileName));
    if (imported?.private && !path.startsWith(imported.directory + sep)) {
      errors.push(`${relative(".", path)}: "${fileName}" is private to its operation`);
    }
  }
}

if (errors.length > 0) {
  console.error(errors.join("\n"));
  process.exitCode = 1;
}
