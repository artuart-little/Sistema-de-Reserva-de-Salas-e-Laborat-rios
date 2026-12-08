/**
 * Cliente HTTP enxuto para a API FastAPI (backend/main.py).
 *
 * Toda validação de regra de negócio acontece no PostgreSQL.
 * Quando o banco rejeita uma operação (HTTP 400/409/403), o backend retorna
 * `{ detail, codigo_sql }` e esta função repassa `detail` diretamente como
 * exceção para ser exibida no popup Toaster.
 *
 * `cache: "no-store"`: o navegador nunca guarda nem reaproveita respostas;
 * toda tela mostra o que está no banco no momento da consulta.
 */

const BASE = import.meta.env.VITE_API_URL || "http://localhost:8000"

async function requisitar(caminho, opcoes = {}) {
  let resposta
  try {
    resposta = await fetch(BASE + caminho, {
      headers: { "Content-Type": "application/json" },
      cache: "no-store",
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
  agendaDia(dataIso, idSala = null) {
    const params = new URLSearchParams({ data: dataIso })
    if (idSala !== null && idSala !== "" && idSala !== "TODAS") {
      params.set("id_sala", String(idSala))
    }
    return requisitar(`/agenda?${params.toString()}`)
  },

  criarReserva(dados) {
    return requisitar("/agendamentos", {
      method: "POST",
      body: JSON.stringify(dados),
    })
  },

  cancelarReserva(idAgendamento, dados) {
    return requisitar(`/agendamentos/${idAgendamento}/cancelar`, {
      method: "PATCH",
      body: JSON.stringify(dados),
    })
  },

  ocupacaoMensal(mesIso) {
    const params = new URLSearchParams({ mes: mesIso })
    return requisitar(`/relatorios/ocupacao-mensal?${params.toString()}`)
  },

  // Rotas auxiliares somente leitura (functions view_all_* e v_reservas_usuario)
  salas() {
    return requisitar("/salas")
  },

  usuarios() {
    return requisitar("/usuarios")
  },

  reservasUsuario(idUser) {
    return requisitar(`/usuarios/${idUser}/agendamentos`)
  },
}
