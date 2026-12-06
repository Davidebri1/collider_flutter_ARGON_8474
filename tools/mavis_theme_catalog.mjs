// Writes the paired theme catalog the edge falls back to when the bucket listing cannot be read.
import fs from "node:fs";
import { toAppShape } from "./cloudflare_worker.js";

const listing = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const paired = toAppShape(listing);
fs.writeFileSync(process.argv[3], JSON.stringify(paired));
console.log("themes:", paired.length, "bytes:", fs.statSync(process.argv[3]).size);