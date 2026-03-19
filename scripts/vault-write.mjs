#!/usr/bin/env node
// deep-research vault writer
// Usage: node scripts/vault-write.mjs <report.md> [--folder <folder>]
//
// Reads a research report markdown file and writes it as a structured
// Obsidian vault note using obsidian-cli.

import { readFileSync, existsSync } from 'fs';
import { basename, resolve } from 'path';
import { execSync } from 'child_process';

const args = process.argv.slice(2);
const reportPath = args[0];
const folderArg = args.indexOf('--folder');
const folder = folderArg >= 0 ? args[folderArg + 1] : null;

if (!reportPath) {
  console.error('Usage: vault-write.mjs <report.md> [--folder <folder>]');
  process.exit(1);
}

if (!existsSync(reportPath)) {
  console.error(`Report not found: ${reportPath}`);
  process.exit(1);
}

const content = readFileSync(reportPath, 'utf-8');
const rawName = basename(reportPath, '.md');

// Extract title from first H1
const titleMatch = content.match(/^#\s+(.+)$/m);
const title = titleMatch ? titleMatch[1].replace(/[:"<>|]/g, '') : rawName;

// Generate note ID from slug
const noteId = rawName.toLowerCase().replace(/[^a-z0-9-]/g, '-').replace(/-+/g, '-').slice(0, 60);
const now = new Date().toISOString().split('T')[0];

// Build frontmatter + content
const noteContent = `---
id: ${noteId}
title: "${title}"
created: "${now}"
modified: "${now}"
tags:
  - research
  - deep-research
topics:
  - "${noteId}"
refs: []
aliases:
  - "${title}"
---

${content}
`;

// Write via obsidian-cli
try {
  const cliArgs = ['create', noteId, '--overwrite', '--content', noteContent];
  if (folder) cliArgs.push('--folder', folder);

  execSync(`obsidian-cli ${cliArgs.map(a => JSON.stringify(a)).join(' ')}`, {
    stdio: 'inherit',
    timeout: 10000
  });
  console.log(`✅ Vault note created: ${noteId}`);
} catch (err) {
  console.error(`❌ Failed to write to vault: ${err.message}`);
  process.exit(1);
}
