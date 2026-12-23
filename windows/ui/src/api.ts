import { invoke, isTauri } from '@tauri-apps/api/core'

export interface Usage { memoryUsed: number; memoryTotal: number; swapUsed: number; swapTotal: number; diskFree: number; diskTotal: number }
export type Level = 'troubled' | 'untidy' | 'healthy'
export interface Reading { usage: Usage; health: { value: number; level: Level; problems: ('disk' | 'swap' | 'memory')[] } }

export type Category = 'active' | 'done' | 'needsCheck'
export type State =
  | { kind: 'main' | 'noCommits' | 'detached' | 'missing' }
  | { kind: 'merged'; into: string }
  | { kind: 'unmerged'; ahead: number | null }
export interface WorkItem {
  repo: string
  worktree: { path: string; head: string; branch: string | null; isMain: boolean; isLocked: boolean }
  state: State
  uncommittedFiles: number | null
  lastCommit: number | null
  localOnlyFiles: string[] | null
  runningProgram: string | null
  category: Category
}
export interface Work { repos: string[]; items: WorkItem[] }

export interface Cleanable {
  worktrees: { path: string; bytes: number }[]
  caches: { id: string; name: string; path: string; bytes: number }[]
}
export type Reason = 'alreadyGone' | 'programsUnknown' | 'changedSinceScan' | 'inUseOrEmpty' | 'filesOpen' | 'gitRefused' | 'notPermitted'
export type Outcome =
  | { kind: 'done'; freed: number; note: { kind: 'branchKept' } | { kind: 'entriesKept'; count: number } | null }
  | { kind: 'skipped' | 'failed'; reason: Reason }
export interface Ran { id: string; outcome: Outcome }

/** In a browser there is no core to ask, so the screens show made-up data. Never in the app itself. */
async function ask<T>(command: string, input?: Record<string, unknown>): Promise<T> {
  if (isTauri()) return invoke<T>(command, input)
  const { answers } = await import('./demo')
  const answer = answers[command]
  return (typeof answer === 'function' ? answer(input) : answer) as T
}

export const readUsage = () => ask<Reading | null>('read_usage')
export const scanWork = () => ask<Work>('scan_work')
export const scanClean = () => ask<Cleanable>('scan_clean')
/** Deletes for good. Only the plan calls this, after the question. */
export const runPlan = (worktrees: string[], caches: string[]) => ask<Ran[]>('run_plan', { worktrees, caches })
