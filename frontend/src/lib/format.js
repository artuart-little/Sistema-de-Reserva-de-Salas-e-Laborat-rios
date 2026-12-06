const DIAS = ["Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"]
const DIAS_LONGOS = ["domingo", "segunda", "terça", "quarta", "quinta", "sexta", "sábado"]
const MESES = ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"]

const pad = (n) => String(n).padStart(2, "0")

export const HORA_MS = 3_600_000
export const DIA_MS = 24 * HORA_MS

export function inicioDoDia(d) {
  const x = new Date(d)
  x.setHours(0, 0, 0, 0)
  return x
}

export function somaDias(d, n) {
  const x = new Date(d)
  x.setDate(x.getDate() + n)
  return x
}

export const mesmoDia = (a, b) =>
  a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()

/** "2026-11-24" no fuso local (valor de <input type="date">) */
export const ymd = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`

export function deYmd(s) {
  const [y, m, d] = s.split("-").map(Number)
  return new Date(y, m - 1, d)
}

export const fmtHora = (d) => `${pad(d.getHours())}:${pad(d.getMinutes())}`
export const fmtIntervalo = (a, b) => `${fmtHora(a)}–${fmtHora(b)}`

/** "Seg, 24 nov" */
export const fmtDiaCurto = (d) => `${DIAS[d.getDay()]}, ${d.getDate()} ${MESES[d.getMonth()]}`

/** "segunda, 24 de nov de 2026" */
export const fmtDiaLongo = (d) =>
  `${DIAS_LONGOS[d.getDay()]}, ${d.getDate()} de ${MESES[d.getMonth()]} de ${d.getFullYear()}`

export const nomeDia = (d) => DIAS[d.getDay()]

/** "hoje", "amanhã", "ontem" ou "Seg, 24 nov" */
export function fmtDiaRelativo(d, agora = new Date()) {
  const diff = Math.round((inicioDoDia(d) - inicioDoDia(agora)) / DIA_MS)
  if (diff === 0) return "Hoje"
  if (diff === 1) return "Amanhã"
  if (diff === -1) return "Ontem"
  return fmtDiaCurto(d)
}

export function fmtDuracao(a, b) {
  const min = Math.round((b - a) / 60000)
  const h = Math.floor(min / 60)
  const m = min % 60
  return m ? `${h}h${pad(m)}` : `${h}h`
}

export function saudacao(d = new Date()) {
  const h = d.getHours()
  if (h < 12) return "Bom dia"
  if (h < 18) return "Boa tarde"
  return "Boa noite"
}

/** horas decimais desde o início de `dia` */
export const horasDesde = (d, dia) => (d - inicioDoDia(dia)) / HORA_MS
