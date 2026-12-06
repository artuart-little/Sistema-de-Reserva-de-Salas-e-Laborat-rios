/**
 * Constantes visuais e helpers de formatação alinhados ao schema PostgreSQL:
 *   - ENUM tipo_sala: SALA_AULA, LABORATORIO, AUDITORIO, SALA_REUNIAO
 *   - ENUM perfil_usuario: PROFESSOR, COORDENADOR, TECNICO, ALUNO
 *   - ENUM status_reserva: ATIVA, CANCELADA, CONCLUIDA
 */

export const TIPOS_SALA = ["SALA_AULA", "LABORATORIO", "AUDITORIO", "SALA_REUNIAO"]

export const TIPO = {
  SALA_AULA: {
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
  SALA_REUNIAO: {
    label: "Sala de Reunião",
    plural: "Salas de Reunião",
    sigla: "SR",
    dot: "bg-reuniao",
    text: "text-reuniao",
    soft: "bg-reuniao/15 text-reuniao",
    bar: "bg-reuniao/20 border-reuniao/50 hover:bg-reuniao/30",
    line: "bg-reuniao",
  },
}

export function tipoInfo(tipo) {
  if (tipo && TIPO[tipo]) {
    return TIPO[tipo]
  }
  return TIPO.SALA_AULA
}

export const PERFIS_USUARIO = ["PROFESSOR", "COORDENADOR", "TECNICO", "ALUNO"]

export const PERFIL_INFO = {
  PROFESSOR: { label: "Professor", cls: "bg-sala/15 text-sala" },
  COORDENADOR: { label: "Coordenador", cls: "bg-success/15 text-success" },
  TECNICO: { label: "Técnico", cls: "bg-aud/15 text-aud" },
  ALUNO: { label: "Aluno", cls: "bg-muted text-muted-foreground" },
}

export function perfilInfo(perfil) {
  if (perfil && PERFIL_INFO[perfil]) {
    return PERFIL_INFO[perfil]
  }
  return { label: perfil || "Usuário", cls: "bg-muted text-muted-foreground" }
}

export function codigoSala(item) {
  if (!item) return "Sala"
  return item.sala_codigo || item.codigo || `Sala #${item.sala_id || item.id}`
}

export function nomeSala(item) {
  if (!item) return "Sala"
  const codigo = item.sala_codigo || item.codigo
  const nome = item.sala_nome || item.nome
  if (codigo && nome) {
    return `${codigo} · ${nome}`
  }
  return codigo || nome || `Sala #${item.sala_id || item.id}`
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
  return usuario.usuario_nome || usuario.nome || `Usuário #${usuario.usuario_id || usuario.id || "?"}`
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
  if (!reserva) {
    return { key: "ATIVA", label: "Ativa", cls: "bg-primary/15 text-primary" }
  }
  if (reserva.status === "CANCELADA") {
    return { key: "CANCELADA", label: "Cancelada", cls: "bg-destructive/15 text-destructive" }
  }
  if (reserva.status === "CONCLUIDA") {
    return { key: "CONCLUIDA", label: "Concluída", cls: "bg-muted text-muted-foreground" }
  }
  if (reserva.fim && reserva.fim <= agora) {
    return { key: "PASSADA", label: "Encerrada", cls: "bg-muted text-muted-foreground" }
  }
  if (reserva.inicio && reserva.fim && reserva.inicio <= agora && reserva.fim > agora) {
    return { key: "AGORA", label: "Em andamento", cls: "bg-success/15 text-success" }
  }
  return { key: "ATIVA", label: "Ativa", cls: "bg-primary/15 text-primary" }
}

/** Converte campos ISO vindos da API em objetos Date (`inicio` e `fim`) */
export function comDatasReserva(lista) {
  const itens = Array.isArray(lista) ? lista : []
  return itens.map((item) => ({
    ...item,
    inicio: new Date(item.inicio),
    fim: new Date(item.fim),
  }))
}
