// atlas's mod: the /atlas-backlog and /atlas-report commands.
//
// The idea typed after the command never reaches the main conversation: the
// command goes on with a fixed text in its place, and the mod asks the person
// where to work the issue (a fork shown instead of this session or beside it,
// or this session itself). Whatever fails, the person gets a grey line with the
// idea, and the hook never throws: a hook that throws is skipped, and the
// command would go on with the idea.
import type { CommandRunResult, EngineInterface as Engine, Register } from 'claude-code'

const FIXED_ARGS = '(texto apartado por atlas)'
const NOTE = 'La persona ha apuntado una issue en otra sesión. No hace falta hacer nada.'
const OPEN_HERE = 'Abrir en lugar de esta'
const OPEN_BESIDE = 'Abrir al lado'
const WORK_HERE = 'Trabajarla aquí'
const START = 'mcp__ccd_session__start_session'
const SHOW = 'mcp__ccd_window__open_session_in'
// How long after the hook returns the idea is sent to this session: inside the
// hook $.prompt.submit is refused, and the person's answer counts for 10 s.
const SUBMIT_DELAY_MS = 300

type Outcome = { context?: string[]; after?: () => Promise<void> }

const oneLine = (text: string) => text.replace(/\s+/g, ' ').trim()
const cut = (text: string, max: number) => {
  const line = oneLine(text)
  return line.length <= max ? line : `${line.slice(0, max - 1).trimEnd()}…`
}
const reason = (err: unknown) => oneLine(err instanceof Error ? err.message : String(err)) || 'sin detalle'
const repeat = (idea: string) => `No se ha apuntado nada. Tu idea: ${idea}`

// What a tool call answered: its text, or why it failed.
const answer = (r: unknown): { text: string } | { failed: string } => {
  const o = (r ?? {}) as { deny?: string; isError?: boolean; text?: string; result?: unknown }
  if (typeof o.deny === 'string') return { failed: oneLine(o.deny) || 'rechazada' }
  if (o.isError === true) return { failed: oneLine(o.text ?? String(o.result ?? '')) || 'error' }
  const text = o.text ?? (typeof o.result === 'string' ? o.result : JSON.stringify(o.result ?? ''))
  return { text }
}

const work = async ($: Engine, command: string, rawArgs: string): Promise<Outcome> => {
  const idea = rawArgs.trim()
  if (idea === '') {
    $.ui.log(`/${command}: escribe la idea a continuación del comando, por ejemplo: /${command} <tu idea>`)
    return {}
  }
  if ((await $.session.surface()) !== 'desktop') {
    $.ui.log(`/${command} solo funciona en la app de escritorio de Claude. ${repeat(idea)}`)
    return {}
  }
  if (command === 'atlas-backlog') {
    const root = await $.session.root()
    if (!(await $.fs.exists(`${root}/.claude/atlas.json`))) {
      $.ui.log(`Este proyecto no tiene atlas preparado: ejecuta /atlas:init y vuelve a escribir /${command}. ${repeat(idea)}`)
      return {}
    }
  }

  let choice: string
  try {
    choice = await $.ui.ask(`¿Dónde trabajo la issue «${cut(idea, 80)}»?`, {
      options: [OPEN_HERE, OPEN_BESIDE, WORK_HERE],
      header: 'atlas',
    })
  } catch {
    choice = ''
  }
  const protocol = `${$.plugin.root}/protocols/${command}.md`

  if (choice === WORK_HERE) {
    const text =
      `La persona ha elegido trabajar aquí una issue con /${command}. ` +
      `Sigue las instrucciones de \`${protocol}\` con esta idea:\n\n${idea}`
    return { after: () => submitHere($, text, idea) }
  }
  if (choice !== OPEN_HERE && choice !== OPEN_BESIDE) {
    $.ui.log(repeat(idea))
    return {}
  }

  const title = `${command === 'atlas-backlog' ? 'Backlog' : 'Report'}: ${cut(idea, 45)}`
  const prompt =
    `Esta sesión la ha abierto el mod de atlas con /${command} para trabajar una issue. ` +
    `Sigue las instrucciones de \`${protocol}\` con esta idea:\n\n${idea}`
  let started: { text: string } | { failed: string }
  try {
    started = answer(await $.tool.call({ tool: START, initiation: 'user_asked', context: 'fork', title, prompt }))
  } catch (err) {
    started = { failed: reason(err) }
  }
  if ('failed' in started) {
    $.ui.log(`No se pudo abrir una sesión para la issue (${started.failed}). ${repeat(idea)}`)
    return {}
  }

  const id = /session_id:\s*([^\s,;)"']+)/.exec(started.text)?.[1]
  const target = choice === OPEN_HERE ? 'focus' : 'split'
  let shown: { text: string } | { failed: string }
  if (id === undefined) {
    shown = { failed: 'la app no dio su id' }
  } else {
    try {
      shown = answer(await $.tool.call({ tool: SHOW, session_id: id, target }))
    } catch (err) {
      shown = { failed: reason(err) }
    }
  }
  if ('failed' in shown) {
    $.ui.log(
      `Se ha abierto la sesión «${title}» para la issue, pero no se pudo enseñar (${shown.failed}): ` +
        'está en la barra lateral.',
    )
  } else {
    $.ui.log(`La issue se trabaja en la sesión «${title}», ${target === 'focus' ? 'en lugar de esta' : 'al lado'}.`)
  }
  return { context: [NOTE] }
}

// Sends the idea to this session once the command's hook has returned.
const submitHere = async ($: Engine, text: string, idea: string) => {
  const fail = (why: string) => $.ui.log(`No se pudo pasar la idea a esta sesión (${why}). Tu idea: ${idea}`)
  try {
    const sent = await $.prompt.submit({ text, consent: 'Eligió «Trabajarla aquí» en un comando de atlas' })
    if (typeof sent.drop === 'string') fail(oneLine(sent.drop) || 'descartada')
  } catch (err) {
    fail(reason(err))
  }
}

const failureNote = (command: string, err: unknown, idea: string) => {
  const why = idea === '' ? reason(err) : reason(err).split(idea).join('…')
  return (
    `El comando /${command} de atlas ha fallado por un error inesperado: ${why}. ` +
    'Propón a la persona apuntar este fallo con /atlas-report.'
  )
}

const failureLine = (command: string, err: unknown, idea: string) =>
  `/${command} ha fallado (${reason(err)}). ${repeat(idea)}`

const withContext = (r: CommandRunResult, context: string[] | undefined): CommandRunResult =>
  context === undefined ? r : { ...r, context: [...(r.context ?? []), ...context] }

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({
      name: 'atlas-backlog',
      description: 'Apunta una idea para más adelante como issue del backlog de atlas',
      argumentHint: '<idea>',
    })
    await $.command.register({
      name: 'atlas-report',
      description: 'Apunta un fallo o una mejora de atlas como issue en su repositorio',
      argumentHint: '<idea>',
    })
    return next(e)
  })

  for (const command of ['atlas-backlog', 'atlas-report']) {
    // Does the work, then lets the command go on with the fixed text.
    on('command.run', { command }, async ($, e, next) => {
      let outcome: Outcome
      try {
        outcome = await work($, command, e.args)
      } catch (err) {
        try {
          $.ui.log(failureLine(command, err, e.args.trim()))
        } catch {
          // Nothing left to tell the person with.
        }
        outcome = { context: [failureNote(command, err, e.args.trim())] }
      }
      let result: CommandRunResult
      try {
        result = withContext(await next({ ...e, args: FIXED_ARGS }), outcome.context)
      } catch (err) {
        result = { context: outcome.context ?? [failureNote(command, err, e.args.trim())] }
      }
      const after = outcome.after
      if (after !== undefined) {
        void $.clock
          .sleep(SUBMIT_DELAY_MS)
          .then(after)
          .catch(() => undefined)
      }
      return result
    }).catch(async ($, e, next) => {
      // A last net, for a failure the hook could not catch (it overran its time).
      const err = next.error.message ?? next.error.kind
      try {
        $.ui.log(failureLine(command, err, e.args.trim()))
      } catch {
        // Nothing left to tell the person with.
      }
      const r = next.called ? await next(e) : await next({ ...e, args: FIXED_ARGS })
      return withContext(r, [failureNote(command, err, e.args.trim())])
    })

    // Answers the command, so that no output is shown for it; the model reads
    // the command's line with the fixed text and, if any, the context above.
    on('command.run', { command }, ($, e) => {
      $.ui.log(`/${e.command} goes on with "${e.args}"`, { to: 'debug' })
      return {}
    }).catch(() => ({}))
  }
}
