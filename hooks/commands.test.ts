import { expect, mock, test } from 'claude-code/testing'
import type { Engine } from 'claude-code/testing'
import type { On } from 'claude-code'

const IDEA = 'mi idea de prueba'
const FIXED = '(texto apartado por atlas)'
const NOTE = 'La persona ha apuntado una issue en otra sesión. No hace falta hacer nada.'
const OPEN_HERE = 'Abrir en lugar de esta'
const OPEN_BESIDE = 'Abrir al lado'
const WORK_HERE = 'Trabajarla aquí'
const OPTIONS = [OPEN_HERE, OPEN_BESIDE, WORK_HERE]
const ROOT = '/proyecto'
const START = 'mcp__ccd_session__start_session'
const SHOW = 'mcp__ccd_window__open_session_in'
const SESSION_TEXT = 'Started session "Backlog: mi idea de prueba" (fork). session_id: local_abc123'

type World = {
  surface?: string
  root?: 'deny'
  atlasJson?: boolean
  answer?: string | 'dismiss'
  start?: 'ok' | 'deny' | 'error' | 'missing'
  show?: 'ok' | 'error'
  submit?: 'ok' | 'drop' | 'missing'
}

type Seen = {
  registered: string[]
  logs: string[]
  debug: string[]
  order: string[]
  asks: { question: string; options: string[]; at: number }[]
  calls: { tool: string; input: Record<string, unknown>; at: number }[]
  submits: { text: string; at: number; returned: boolean }[]
  returned: boolean
  now: () => number
  advance: (ms: number) => Promise<void>
}

const nth = <T>(list: readonly T[], i: number): T => {
  const item = list[i]
  if (item === undefined) throw new Error(`nothing at ${i} of ${JSON.stringify(list)}`)
  return item
}

// The world beneath the mod: the app's tools, the dialog, the clock and the session.
const world = (on: On, w: World = {}): Seen => {
  const clock = mock.clock(on)
  const seen: Seen = {
    registered: [],
    logs: [],
    debug: [],
    order: [],
    asks: [],
    calls: [],
    submits: [],
    returned: false,
    now: () => clock.now(),
    advance: ms => clock.advance(ms),
  }
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('command.register', (_, e) => {
    seen.registered.push(e.name)
    return { value: { command: e.name } } as never
  })
  on('ui.log', (_, e) => {
    ;(e.to === 'debug' ? seen.debug : seen.logs).push(e.text)
    return { value: undefined } as never
  })
  on('session.surface', () => ({ value: w.surface ?? 'desktop' }) as never)
  on('session.surfaces', () => ({ value: [w.surface ?? 'desktop'] }) as never)
  on('session.root', () => (w.root === 'deny' ? { deny: 'no root here' } : { value: ROOT }) as never)
  on('fs.exists', (_, e) =>
    ({ value: e.path === `${ROOT}/.claude/atlas.json` && w.atlasJson !== false }) as never)
  on('tool.call', { tool: 'AskUserQuestion' }, (_, e) => {
    const q = nth(e.questions, 0)
    seen.order.push('ask')
    seen.asks.push({ question: q.question, options: q.options.map(o => o.label), at: clock.now() })
    if (w.answer === 'dismiss') return { deny: 'The user dismissed the question.' }
    return { result: { questions: e.questions, answers: { [q.question]: w.answer ?? OPEN_HERE } } } as never
  })
  if (w.start !== 'missing') {
    on('tool.call', { tool: START }, (_, e) => {
      seen.order.push(START)
      seen.calls.push({ tool: START, input: { ...e }, at: clock.now() })
      if (w.start === 'deny') return { deny: 'start_session refused' }
      if (w.start === 'error') return { isError: true, result: 'boom', text: 'start_session failed' } as never
      return { result: SESSION_TEXT, text: SESSION_TEXT } as never
    })
  }
  on('tool.call', { tool: SHOW }, (_, e) => {
    seen.order.push(SHOW)
    seen.calls.push({ tool: SHOW, input: { ...e }, at: clock.now() })
    if (w.show === 'error') return { isError: true, result: 'no', text: 'Refused: the message box has focus' } as never
    return { result: 'Shown', text: 'Shown' } as never
  })
  if (w.submit !== 'missing') {
    on('prompt.submit', (_, e) => {
      seen.submits.push({ text: e.text, at: clock.now(), returned: seen.returned })
      return (w.submit === 'drop' ? { drop: 'no' } : { text: e.text }) as never
    })
  }
  return seen
}

const run = async ($: Engine, seen: Seen, command: string, args: string) => {
  await $.session.start({ cwd: ROOT, surface: 'desktop', isInteractive: true })
  const result = await $.command.run({
    command,
    args,
    origin: { kind: 'composer' },
    presentation: { isFullscreen: false, columns: 80 },
  })
  seen.returned = true
  return result
}

// What the command went on with, as the mod's answering hook records it in the debug log.
const goesOnWith = (seen: Seen) =>
  seen.debug.flatMap(l => /goes on with "(.*)"$/.exec(l)?.[1] ?? [])

const logged = (seen: Seen, ...parts: string[]) =>
  seen.logs.some(l => parts.every(p => l.includes(p)))

test('registers exactly atlas-backlog and atlas-report', async ($, on) => {
  const seen = world(on)
  await $.session.start({ cwd: ROOT, surface: 'desktop', isInteractive: true })
  expect([...seen.registered].sort()).toEqual(['atlas-backlog', 'atlas-report'])
})

for (const command of ['atlas-backlog', 'atlas-report']) {
  test(`${command}: asks before opening anything, with the idea and the three options`, async ($, on) => {
    const seen = world(on)
    await run($, seen, command, IDEA)
    expect(goesOnWith(seen)).toEqual([FIXED])
    expect(seen.asks.length).toBe(1)
    expect(nth(seen.asks, 0).question).toContain(IDEA)
    expect(nth(seen.asks, 0).options).toEqual(OPTIONS)
    expect(seen.order.slice(0, 2)).toEqual(['ask', START])
  })

  test(`${command}: "Abrir en lugar de esta" forks and shows it in focus`, async ($, on) => {
    const seen = world(on, { answer: OPEN_HERE })
    const result = await run($, seen, command, IDEA)
    expect(goesOnWith(seen)).toEqual([FIXED])
    expect(seen.calls.map(c => c.tool)).toEqual([START, SHOW])
    const start = nth(seen.calls, 0).input
    expect(start.context).toBe('fork')
    expect(start.initiation).toBe('user_asked')
    const prompt = String(start.prompt)
    expect(prompt).toContain(IDEA)
    expect(prompt).toContain(`/protocols/${command}.md`)
    expect(prompt).toContain('mod de atlas')
    expect(nth(seen.calls, 1).input.session_id).toBe('local_abc123')
    expect(nth(seen.calls, 1).input.target).toBe('focus')
    expect(result.context).toEqual([NOTE])
    expect(seen.logs.length).toBeGreaterThan(0)
    expect(seen.submits).toEqual([])
  })
}

test('the brief names the protocol by its absolute path under the plugin root', async ($, on) => {
  const seen = world(on, { answer: OPEN_HERE })
  await run($, seen, 'atlas-report', IDEA)
  expect(goesOnWith(seen)).toEqual([FIXED])
  const prompt = String(nth(seen.calls, 0).input.prompt)
  const path = /([^\s`'"]*\/protocols\/atlas-report\.md)/.exec(prompt)?.[1] ?? ''
  expect(path.startsWith('/'), prompt).toBe(true)
  expect(path.endsWith('/protocols/atlas-report.md')).toBe(true)
  expect(prompt).not.toContain('atlas-backlog.md')
})

test('"Abrir al lado" shows the fork in a split', async ($, on) => {
  const seen = world(on, { answer: OPEN_BESIDE })
  const result = await run($, seen, 'atlas-backlog', IDEA)
  expect(goesOnWith(seen)).toEqual([FIXED])
  expect(seen.calls.map(c => c.tool)).toEqual([START, SHOW])
  expect(nth(seen.calls, 1).input.target).toBe('split')
  expect(result.context).toEqual([NOTE])
})

test('"Trabajarla aquí" sends the idea to this session after the hook returns, within 10 s', async ($, on) => {
  const seen = world(on, { answer: WORK_HERE })
  const result = await run($, seen, 'atlas-report', IDEA)
  expect(goesOnWith(seen)).toEqual([FIXED])
  expect(seen.calls).toEqual([])
  expect(result.context).toBeUndefined()
  expect(seen.submits).toEqual([])
  await seen.advance(9_000)
  expect(seen.submits.length).toBe(1)
  const sent = nth(seen.submits, 0)
  expect(sent.returned).toBe(true)
  expect(sent.at - nth(seen.asks, 0).at).toBeLessThan(10_000)
  expect(sent.text).toContain(IDEA)
  expect(sent.text).toContain('/protocols/atlas-report.md')
})

for (const submit of ['drop', 'missing'] as const) {
  test(`"Trabajarla aquí": a ${submit === 'drop' ? 'dropped' : 'failed'} submit says so and repeats the idea`, async ($, on) => {
    const seen = world(on, { answer: WORK_HERE, submit })
    await run($, seen, 'atlas-backlog', IDEA)
    expect(goesOnWith(seen)).toEqual([FIXED])
    await seen.advance(9_000)
    expect(logged(seen, IDEA)).toBe(true)
  })
}

for (const answer of ['dismiss', 'mejor mañana']) {
  test(`answer "${answer}": nothing opened, nothing for the model, the idea repeated`, async ($, on) => {
    const seen = world(on, { answer })
    const result = await run($, seen, 'atlas-backlog', IDEA)
    expect(goesOnWith(seen)).toEqual([FIXED])
    await seen.advance(9_000)
    expect(seen.calls).toEqual([])
    expect(seen.submits).toEqual([])
    expect(result.context).toBeUndefined()
    expect(logged(seen, IDEA)).toBe(true)
  })
}

for (const start of ['deny', 'error', 'missing'] as const) {
  test(`start_session ${start}: the failure and the idea in a grey line, nothing for the model`, async ($, on) => {
    const seen = world(on, { start })
    const result = await run($, seen, 'atlas-backlog', IDEA)
    expect(goesOnWith(seen)).toEqual([FIXED])
    expect(seen.calls.filter(c => c.tool === SHOW)).toEqual([])
    expect(result.context).toBeUndefined()
    expect(logged(seen, IDEA)).toBe(true)
  })
}

test('start_session works but open_session_in fails: the session name, and the note', async ($, on) => {
  const seen = world(on, { show: 'error' })
  const result = await run($, seen, 'atlas-backlog', IDEA)
  expect(goesOnWith(seen)).toEqual([FIXED])
  expect(seen.calls.map(c => c.tool)).toEqual([START, SHOW])
  const title = String(nth(seen.calls, 0).input.title)
  expect(title.length).toBeGreaterThan(0)
  expect(logged(seen, title, 'barra lateral')).toBe(true)
  expect(result.context).toEqual([NOTE])
})

test('outside the desktop app: no question, a grey line with the idea', async ($, on) => {
  const seen = world(on, { surface: 'terminal' })
  const result = await run($, seen, 'atlas-report', IDEA)
  expect(goesOnWith(seen)).toEqual([FIXED])
  expect(seen.asks).toEqual([])
  expect(seen.calls).toEqual([])
  expect(result.context).toBeUndefined()
  expect(logged(seen, 'app de escritorio', IDEA)).toBe(true)
})

test('no text: no question, a grey line asks for the idea', async ($, on) => {
  const seen = world(on)
  const result = await run($, seen, 'atlas-backlog', '   ')
  expect(goesOnWith(seen)).toEqual([FIXED])
  expect(seen.asks).toEqual([])
  expect(seen.calls).toEqual([])
  expect(result.context).toBeUndefined()
  expect(logged(seen, 'escribe la idea')).toBe(true)
})

test('/atlas-backlog without .claude/atlas.json: no question, /atlas:init and the idea', async ($, on) => {
  const seen = world(on, { atlasJson: false })
  const result = await run($, seen, 'atlas-backlog', IDEA)
  expect(goesOnWith(seen)).toEqual([FIXED])
  expect(seen.asks).toEqual([])
  expect(seen.calls).toEqual([])
  expect(result.context).toBeUndefined()
  expect(logged(seen, '/atlas:init', IDEA)).toBe(true)
})

test('/atlas-report does not need .claude/atlas.json', async ($, on) => {
  const seen = world(on, { atlasJson: false })
  await run($, seen, 'atlas-report', IDEA)
  expect(goesOnWith(seen)).toEqual([FIXED])
  expect(seen.asks.length).toBe(1)
})

test('an unexpected error inside the hook is caught: fixed args, the idea, a note with /atlas-report', async ($, on) => {
  const seen = world(on, { root: 'deny' })
  const result = await run($, seen, 'atlas-backlog', IDEA)
  expect(goesOnWith(seen)).toEqual([FIXED])
  expect(logged(seen, IDEA)).toBe(true)
  expect(result.context?.length).toBe(1)
  expect(result.context?.[0]).toContain('no root here')
  expect(result.context?.[0]).toContain('/atlas-report')
  expect(result.context?.[0]).not.toContain(IDEA)
})
