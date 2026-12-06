/**
 * Cliente HTTP enxuto para a API FastAPI (backend/main.py).
 *
 * Toda validação de regra de negócio acontece no PostgreSQL.
 * Quando o banco rejeita uma operação (HTTP 400/409/403), o backend retorna
 * `{ detail, codigo_sql }` e esta função repassa `detail` diretamente como
 * exceção para ser exibida no popup Toaster.
 */

const BASE = import.meta.env.VITE_API_URL || "http://localhost:8000"

async function requisitar(caminho, opcoes = {}) {
  let resposta
  try {
    resposta = await fetch(BASE + caminho, {
      headers: { "Content-Type": "application/json" },
      ...opcoes,
    })
  } catch {
    throw new Error(`Não foi possível conectar à API (${BASE}). Verifique se o FastAPI está em execução.`)
  }

  let corpo = null
  try {
    corpo = await resposta.json()
  } catch {
    corpo = null
  }

  if (!resposta.ok) {
    let mensagem = `Erro HTTP ${resposta.status}`
    if (corpo && typeof corpo.detail === "string") {
      mensagem = corpo.detail
    } else if (corpo && Array.isArray(corpo.detail)) {
      mensagem = corpo.detail.map((item) => item.msg).join("; ")
    }
    throw new Error(mensagem)
  }

  return corpo
}

export const api = {
  // 4 Funcionalidades obrigatórias do enunciado
  agendaDia(dataIso, salaId = null) {
    const params = new URLSearchParams({ data: dataIso })
    if (salaId !== null && salaId !== "" && salaId !== "TODAS") {
      params.set("sala_id", String(salaId))
    }
    return requisitar(`/agenda?${params.toString()}`)
  },

  criarReserva(dados) {
    return requisitar("/reservas", {
      method: "POST",
      body: JSON.stringify(dados),
    })
  },

  cancelarReserva(reservaId, dados) {
    return requisitar(`/reservas/${reservaId}/cancelar`, {
      method: "PATCH",
      body: JSON.stringify(dados),
    })
  },

  ocupacaoMensal(mesIso) {
    const params = new URLSearchParams({ mes: mesIso })
    return requisitar(`/relatorios/ocupacao-mensal?${params.toString()}`)
  },

  // 3 Rotas auxiliares somente leitura (apenas sobre VIEWs da role app_reservas)
  salas() {
    return requisitar("/salas")
  },

  usuarios() {
    return requisitar("/usuarios")
  },

  reservasUsuario(usuarioId) {
    return requisitar(`/usuarios/${usuarioId}/reservas`)
  },
}
