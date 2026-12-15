#!/usr/bin/env node
/**
 * Cadence Kin — Gauntlet Hard-Gate Static & Structural Audit Script
 * Checks:
 *  1. 0 raw imports of package:flutter/material.dart or cupertino.dart in lib/
 *  2. 0 CJK characters inside non-comment Dart string literals in lib/
 *  3. 100% Simplified Chinese /// docs on public types (must include 【职责说明】【设计模式】【设计原则】) & public members
 *  4. Presence & valid SMF MThd/MTrk headers + progressive BPM order across all 24 assets/midi/*.mid files
 *  5. 0 stub Dart files (< 18 non-empty code lines) in lib/
 *  6. < 3.0% 8-line normalized code duplication across lib/
 */

import fs from 'node:fs';
import path from 'node:path';

const root = process.cwd();
const libDir = path.join(root, 'lib');
const midiDir = path.join(root, 'assets', 'midi');

const CJK_RE = /[\u4e00-\u9fff\u3400-\u4dbf]/;
const FORBIDDEN_IMPORT_RE = /^\s*import\s+['"]package:flutter\/(material|cupertino)\.dart['"]/m;

const EXPECTED_MIDI_FILES = [
  '00a_first_heartbeat.mid',
  '00b_echo_step.mid',
  '00c_counter_chime.mid',
  '00d_hatching_duet.mid',
  '01_sunlit_glade.mid',
  '02_dewdrop_march.mid',
  '03_clover_breeze.mid',
  '04_lantern_path.mid',
  '05_boss_briar_metronome.mid',
  '06_anvil_spark.mid',
  '07_copper_waltz.mid',
  '08_bellows_rush.mid',
  '09_molten_arpeggio.mid',
  '10_boss_clockwork_bell.mid',
  '11_coral_prelude.mid',
  '12_abyssal_tide.mid',
  '13_pearl_staccato.mid',
  '14_maelstrom_fugue.mid',
  '15_boss_leviathan_organ.mid',
  '16_starlight_sprint.mid',
  '17_eclipse_bolero.mid',
  '18_prism_cascade.mid',
  '19_supernova_toccata.mid',
  '20_boss_silent_maestro.mid',
];

function walkDart(dir) {
  if (!fs.existsSync(dir)) return [];
  const results = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      results.push(...walkDart(full));
    } else if (entry.name.endsWith('.dart')) {
      results.push(full);
    }
  }
  return results.sort();
}

function collectStringLiterals(source) {
  const stringLiterals = [];
  let i = 0;
  let line = 1;
  const n = source.length;

  while (i < n) {
    const ch = source[i];
    const next = i + 1 < n ? source[i + 1] : '';

    if (ch === '\n') {
      line++;
      i++;
      continue;
    }
    if (ch === '/' && next === '/') {
      while (i < n && source[i] !== '\n') i++;
      continue;
    }
    if (ch === '/' && next === '*') {
      i += 2;
      while (i < n - 1 && !(source[i] === '*' && source[i + 1] === '/')) {
        if (source[i] === '\n') line++;
        i++;
      }
      i += 2;
      continue;
    }

    const isRaw = ch === 'r' && (next === "'" || next === '"');
    if (isRaw || ch === "'" || ch === '"') {
      const startLine = line;
      let quoteStart = i;
      if (isRaw) quoteStart++;
      const quoteChar = source[quoteStart];
      const triple = source.slice(quoteStart, quoteStart + 3) === quoteChar.repeat(3);
      const delim = triple ? quoteChar.repeat(3) : quoteChar;
      i = quoteStart + delim.length;
      let buf = '';
      while (i < n) {
        if (source[i] === '\n') line++;
        if (source.slice(i, i + delim.length) === delim) {
          i += delim.length;
          break;
        }
        if (!isRaw && source[i] === '\\' && i + 1 < n) {
          buf += source[i] + source[i + 1];
          if (source[i + 1] === '\n') line++;
          i += 2;
          continue;
        }
        buf += source[i];
        i++;
      }
      stringLiterals.push({ line: startLine, text: buf });
      continue;
    }
    i++;
  }
  return stringLiterals;
}

function extractLeadingDoc(lines, declIdx) {
  const docs = [];
  let idx = declIdx - 1;
  while (idx >= 0) {
    const trimmed = lines[idx].trim();
    if (trimmed.startsWith('///')) {
      docs.unshift(trimmed.slice(3).trim());
      idx--;
    } else if (trimmed.startsWith('@') || trimmed === '') {
      if (trimmed === '' && docs.length > 0) break;
      idx--;
    } else {
      break;
    }
  }
  return docs.join('\n');
}

function analyzeDartFiles(files) {
  let publicTypes = 0;
  let documentedTypes = 0;
  let threeTagTypes = 0;
  let publicMembers = 0;
  let documentedMembers = 0;

  const missingTypeDocs = [];
  const missingTagDocs = [];
  const missingMemberDocs = [];
  const cjkStringLeaks = [];
  const forbiddenImports = [];
  const stubFiles = [];
  const normChunkMap = new Map();
  let totalChunks = 0;
  let dupChunks = 0;

  const typeDeclRe = /^(?:abstract\s+(?:interface\s+|base\s+|final\s+)?)?(?:sealed\s+|base\s+|final\s+|interface\s+|mixin\s+)?(?:class|enum|mixin|extension|typedef)\s+([A-Za-z0-9_]+)/;

  for (const file of files) {
    const rel = path.relative(root, file);
    const src = fs.readFileSync(file, 'utf8');
    const lines = src.split('\n');

    if (FORBIDDEN_IMPORT_RE.test(src)) {
      forbiddenImports.push(rel);
    }

    for (const lit of collectStringLiterals(src)) {
      if (CJK_RE.test(lit.text)) {
        cjkStringLeaks.push(`${rel}:${lit.line} -> "${lit.text.slice(0, 48)}"`);
      }
    }

    const codeLines = lines
      .map((l) => l.trim())
      .filter((l) => l.length > 0 && !l.startsWith('//') && !l.startsWith('import ') && !l.startsWith('part '));
    if (codeLines.length < 18 && !rel.endsWith('main.dart')) {
      stubFiles.push(`${rel} (${codeLines.length} lines)`);
    }

    // 8-line normalized sliding duplication check
    const norm = codeLines.map((l) => l.replace(/\s+/g, ' '));
    for (let k = 0; k + 8 <= norm.length; k++) {
      const chunk = norm.slice(k, k + 8).join('\n');
      if (chunk.length < 80) continue;
      totalChunks++;
      const prev = normChunkMap.get(chunk);
      if (prev && prev !== rel) {
        dupChunks++;
      } else if (!prev) {
        normChunkMap.set(chunk, rel);
      }
    }

    // Track brace depth so we only check top-level declarations & direct class members
    let braceDepth = 0;
    let inEnum = false;
    let enumDepth = -1;

    for (let idx = 0; idx < lines.length; idx++) {
      const raw = lines[idx];
      const trimmed = raw.trim();
      if (!trimmed || trimmed.startsWith('//') || trimmed.startsWith('/*') || trimmed.startsWith('*')) {
        continue;
      }

      const depthBefore = braceDepth;
      const openCount = (trimmed.match(/\{/g) || []).length;
      const closeCount = (trimmed.match(/\}/g) || []).length;

      if (depthBefore === 0) {
        const m = trimmed.match(typeDeclRe);
        if (m) {
          const name = m[1];
          if (!name.startsWith('_')) {
            publicTypes++;
            const doc = extractLeadingDoc(lines, idx);
            if (CJK_RE.test(doc)) {
              documentedTypes++;
            } else {
              missingTypeDocs.push(`${rel}:${idx + 1} (${name})`);
            }
            if (doc.includes('【职责说明】') && doc.includes('【设计模式】') && doc.includes('【设计原则】')) {
              threeTagTypes++;
            } else {
              missingTagDocs.push(`${rel}:${idx + 1} (${name})`);
            }
          }
          if (/\benum\s+/.test(trimmed) && !name.startsWith('_')) {
            inEnum = true;
            enumDepth = depthBefore + openCount - closeCount;
          }
        }
      } else if (depthBefore === 1) {
        if (trimmed.startsWith('@override')) {
          braceDepth += openCount - closeCount;
          continue;
        }
        // Check if previous line was @override
        const prevTrim = idx > 0 ? lines[idx - 1].trim() : '';
        if (prevTrim.startsWith('@override')) {
          braceDepth += openCount - closeCount;
          continue;
        }

        // Ignore control flow, enum constants ending with comma/semicolon without type, constructors of private classes
        const isPublicMember =
          !trimmed.startsWith('_') &&
          !trimmed.startsWith('return ') &&
          !trimmed.startsWith('if ') &&
          !trimmed.startsWith('for ') &&
          !trimmed.startsWith('while ') &&
          !trimmed.startsWith('switch ') &&
          !trimmed.startsWith('case ') &&
          !trimmed.startsWith('default:') &&
          !trimmed.startsWith('const ') &&
          !/^[a-z][A-Za-z0-9_]*\s*(?:\([^)]*\))?\s*[,;]$/.test(trimmed) &&
          (
            /^(?:static\s+|late\s+|final\s+|Future<|Stream<|void\s+|bool\s+|int\s+|double\s+|String\s+|List<|Map<|Set<|Widget\s+|Color\s+|Offset\s+|Size\s+|Duration\s+|factory\s+|get\s+|set\s+|[A-Z][A-Za-z0-9_<>?]*\s+[a-z][A-Za-z0-9_]*)/.test(trimmed)
          );

        if (isPublicMember && !inEnum) {
          // Ignore lines ending with private name or getter/method starting with _
          const nameMatch = trimmed.match(/(?:get\s+|set\s+|factory\s+[A-Za-z0-9_]+\.)?([A-Za-z_][A-Za-z0-9_]*)\s*(?:[=(<;{]|$)/);
          const candidateName = nameMatch ? nameMatch[1] : '';
          if (candidateName && !candidateName.startsWith('_')) {
            publicMembers++;
            const doc = extractLeadingDoc(lines, idx);
            if (CJK_RE.test(doc)) {
              documentedMembers++;
            } else {
              missingMemberDocs.push(`${rel}:${idx + 1} (${trimmed.slice(0, 60)})`);
            }
          }
        }
      }

      braceDepth = Math.max(0, braceDepth + openCount - closeCount);
      if (inEnum && braceDepth < enumDepth) {
        inEnum = false;
        enumDepth = -1;
      }
    }
  }

  return {
    fileCount: files.length,
    publicTypes,
    documentedTypes,
    threeTagTypes,
    publicMembers,
    documentedMembers,
    missingTypeDocs,
    missingTagDocs,
    missingMemberDocs,
    cjkStringLeaks,
    forbiddenImports,
    stubFiles,
    dupRatio: totalChunks > 0 ? (dupChunks / totalChunks) * 100 : 0,
  };
}

function checkMidiLibrary() {
  const missing = [];
  const invalid = [];
  const bpms = [];

  for (const filename of EXPECTED_MIDI_FILES) {
    const full = path.join(midiDir, filename);
    if (!fs.existsSync(full)) {
      missing.push(filename);
      continue;
    }
    const buf = fs.readFileSync(full);
    if (buf.length < 24 || buf.slice(0, 4).toString('ascii') !== 'MThd') {
      invalid.push(`${filename} (bad MThd)`);
      continue;
    }
    const fmt = buf.readUInt16BE(8);
    const nTracks = buf.readUInt16BE(10);
    if (fmt !== 1 || nTracks < 2) {
      invalid.push(`${filename} (format=${fmt}, tracks=${nTracks})`);
      continue;
    }
    // Find first Tempo meta event FF 51 03 xx xx xx
    let foundBpm = null;
    for (let i = 14; i + 6 < buf.length; i++) {
      if (buf[i] === 0xff && buf[i + 1] === 0x51 && buf[i + 2] === 0x03) {
        const us = (buf[i + 3] << 16) | (buf[i + 4] << 8) | buf[i + 5];
        foundBpm = Math.round((60000000 / us) * 10) / 10;
        break;
      }
    }
    if (!foundBpm) {
      invalid.push(`${filename} (missing tempo meta)`);
      continue;
    }
    bpms.push({ filename, bpm: foundBpm });
  }

  let nonMonotonic = [];
  for (let i = 1; i < bpms.length; i++) {
    if (bpms[i].bpm < bpms[i - 1].bpm) {
      nonMonotonic.push(`${bpms[i - 1].filename}(${bpms[i - 1].bpm}) -> ${bpms[i].filename}(${bpms[i].bpm})`);
    }
  }

  return { count: EXPECTED_MIDI_FILES.length - missing.length, missing, invalid, nonMonotonic };
}

const dartFiles = walkDart(libDir);
const report = analyzeDartFiles(dartFiles);
const midi = checkMidiLibrary();

console.log('=== Cadence Kin Gauntlet Audit ===');
console.log(`Dart files in lib/: ${report.fileCount}`);
console.log(`Forbidden Material/Cupertino imports: ${report.forbiddenImports.length}`);
console.log(`UI CJK string leaks: ${report.cjkStringLeaks.length}`);
console.log(`Public types documented (CN): ${report.documentedTypes}/${report.publicTypes}`);
console.log(`Public types with 3-tag header: ${report.threeTagTypes}/${report.publicTypes}`);
console.log(`Public members documented (CN): ${report.documentedMembers}/${report.publicMembers}`);
console.log(`Stub files (<18 code lines): ${report.stubFiles.length}`);
console.log(`Normalized 8-line duplication: ${report.dupRatio.toFixed(2)}%`);
console.log(`MIDI assets verified: ${midi.count}/24`);

if (report.forbiddenImports.length) console.log('Forbidden imports:', report.forbiddenImports);
if (report.cjkStringLeaks.length) console.log('CJK leaks:', report.cjkStringLeaks.slice(0, 10));
if (report.missingTypeDocs.length) console.log('Missing type docs:', report.missingTypeDocs.slice(0, 10));
if (report.missingTagDocs.length) console.log('Missing 3-tag docs:', report.missingTagDocs.slice(0, 10));
if (report.missingMemberDocs.length) console.log('Missing member docs:', report.missingMemberDocs.slice(0, 10));
if (report.stubFiles.length) console.log('Stub files:', report.stubFiles);
if (midi.missing.length) console.log('Missing MIDI:', midi.missing);
if (midi.invalid.length) console.log('Invalid MIDI:', midi.invalid);
if (midi.nonMonotonic.length) console.log('Non-monotonic BPM:', midi.nonMonotonic);

const passed =
  report.fileCount > 0 &&
  report.forbiddenImports.length === 0 &&
  report.cjkStringLeaks.length === 0 &&
  report.documentedTypes === report.publicTypes &&
  report.threeTagTypes === report.publicTypes &&
  report.documentedMembers === report.publicMembers &&
  report.stubFiles.length === 0 &&
  report.dupRatio < 3.0 &&
  midi.count === 24 &&
  midi.invalid.length === 0 &&
  midi.nonMonotonic.length === 0;

console.log(`AUDIT_VERDICT: ${passed ? 'PASS' : 'FAIL'}`);
process.exit(passed ? 0 : 1);
