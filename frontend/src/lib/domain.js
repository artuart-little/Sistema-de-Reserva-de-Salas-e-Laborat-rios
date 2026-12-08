/**
 * Constantes visuais e helpers de formatação alinhados ao schema PostgreSQL:
 *   - ENUM role_sala: SALA, LABORATORIO, AUDITORIO
 *   - ENUM role_user (cargo): ADMIN, VIEW, MODERADOR, PROFESSOR
 *   - ENUM status_agendamento: ATIVO, CANCELADO
 */

export const TIPOS_SALA = ["SALA", "LABORATORIO", "AUDITORIO"]

export const TIPO = {
  SALA: {
    label: "Sala de Aula",
    plural: "Salas de Aula",
    sigla: "SA",
    dot: "bg-sala",
    text: "text-sala",
    soft: "bg-sala/15 text-sala",
    bar: "bg-sala/20 border-sala/50 hover:bg-sala/30",
    line: "bg-sala",
  },
  LABORATORIO: {
    label: "Laboratório",
    plural: "Laboratórios",
    sigla: "LB",
    dot: "bg-lab",
    text: "text-lab",
    soft: "bg-lab/15 text-lab",
    bar: "bg-lab/20 border-lab/50 hover:bg-lab/30",
    line: "bg-lab",
  },
  AUDITORIO: {
    label: "Auditório",
    plural: "Auditórios",
    sigla: "AU",
    dot: "bg-aud",
    text: "text-aud",
    soft: "bg-aud/15 text-aud",
    bar: "bg-aud/20 border-aud/50 hover:bg-aud/30",
    line: "bg-aud",
  },
}

export function tipoInfo(tipo) {
  if (tipo && TIPO[tipo]) {
    return TIPO[tipo]
  }
  return TIPO.SALA
}

export const CARGOS = ["ADMIN", "MODERADOR", "PROFESSOR", "VIEW"]

export const CARGO_INFO = {
  ADMIN: { label: "Admin", cls: "bg-success/15 text-success" },
  MODERADOR: { label: "Moderador", cls: "bg-aud/15 text-aud" },
  PROFESSOR: { label: "Professor", cls: "bg-sala/15 text-sala" },
  VIEW: { label: "Visitante", cls: "bg-muted text-muted-foreground" },
}

export function cargoInfo(cargo) {
  if (cargo && CARGO_INFO[cargo]) {
    return CARGO_INFO[cargo]
  }
  return { label: cargo || "Usuário", cls: "bg-muted text-muted-foreground" }
}

/** ADMIN e MODERADOR podem cancelar agendamentos de outros (tem_permissao no banco) */
export const ehGestor = (usuario) => usuario?.cargo === "ADMIN" || usuario?.cargo === "MODERADOR"

/** "Laboratório 5" — a tabela sala não tem nome, só tipo e id */
export function nomeSala(item) {
  if (!item) return "Sala"
  return `${tipoInfo(item.tipo_sala).label} ${item.id_sala}`
}

const AVATAR = [
  "bg-[#6b4e2e] text-[#f3d9b1]",
  "bg-[#2e4a6b] text-[#c4daf5]",
  "bg-[#2e5b46] text-[#bfe8d3]",
  "bg-[#5b2e3e] text-[#f2c4d3]",
  "bg-[#4a3f6b] text-[#d7cff5]",
  "bg-[#5e4a22] text-[#f0dca6]",
  "bg-[#3a3f44] text-[#d6dbe0]",
  "bg-[#6b3a2e] text-[#f5cdbf]",
]

export function corAvatar(id) {
  const indice = Math.abs(Number(id) || 0) % AVATAR.length
  return AVATAR[indice]
}

export function nomeUsuario(usuario) {
  if (!usuario) return "Usuário"
  return usuario.usuario || usuario.nome || `Usuário #${usuario.id_user || usuario.id || "?"}`
}

export function primeiroNome(usuario) {
  const completo = nomeUsuario(usuario).trim()
  const partes = completo.split(/\s+/)
  return partes[0] || "Usuário"
}

export function iniciais(usuario) {
  if (!usuario) return "?"
  const partes = nomeUsuario(usuario).trim().split(/\s+/).filter(Boolean)
  if (partes.length >= 2) {
    return (partes[0][0] + partes[partes.length - 1][0]).toUpperCase()
  }
  if (partes.length === 1) {
    return partes[0].slice(0, 2).toUpperCase()
  }
  return "?"
}

/** Classificação visual combinando status do PostgreSQL e horário exato atual */
export function statusVisualReserva(reserva, agora = new Date()) {
  if (reserva?.status === "CANCELADO") {
    return { key: "CANCELADO", label: "Cancelado", cls: "bg-destructive/15 text-destructive" }
  }
  if (reserva?.fim && reserva.fim <= agora) {
    return { key: "PASSADO", label: "Encerrado", cls: "bg-muted text-muted-foreground" }
  }
  if (reserva?.inicio && reserva.inicio <= agora) {
    return { key: "AGORA", label: "Em andamento", cls: "bg-success/15 text-success" }
  }
  return { key: "ATIVO", label: "Ativo", cls: "bg-primary/15 text-primary" }
}

/**
 * Cria `inicio` e `fim` (Date) a partir do que a API devolve:
 *   - v_reservas_usuario: data_in / data_out (timestamptz);
 *   - v_agenda_dia: dia + hora_inicio / hora_fim.
 */
export function comDatasReserva(lista) {
  const itens = Array.isArray(lista) ? lista : []
  return itens.map((item) => ({
    ...item,
    inicio: new Date(item.data_in ?? `${item.dia}T${item.hora_inicio}`),
    fim: new Date(item.data_out ?? `${item.dia}T${item.hora_fim}`),
  }))
}
