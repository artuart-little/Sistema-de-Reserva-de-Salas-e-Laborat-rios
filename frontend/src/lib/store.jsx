import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react"
import { api } from "@/api"
import { TIPOS_SALA } from "@/lib/domain"

const DataCtx = createContext(null)

function lerLocal(chave, padrao) {
  try {
    const valor = localStorage.getItem(chave)
    if (valor === null) return padrao
    return JSON.parse(valor)
  } catch {
    return padrao
  }
}

function gravarLocal(chave, valor) {
  try {
    localStorage.setItem(chave, JSON.stringify(valor))
  } catch {
    /* modo privado */
  }
}

/**
 * Carrega apenas os catálogos leves (`v_salas` e `v_usuarios`)
 * para popular dropdowns e mantém um contador `versao` para que cada página
 * consulte sob demanda apenas o recorte filtrado no PostgreSQL (dia/mês/usuário).
 */
export function DataProvider({ children }) {
  const [salasBrutas, setSalasBrutas] = useState([])
  const [usuariosBrutos, setUsuariosBrutos] = useState([])
  const [status, setStatus] = useState({ loading: true, error: null, carregado: false })
  const [versao, setVersao] = useState(0)
  const [atorId, setAtorIdState] = useState(() => lerLocal("ator_reservas", 1))

  const recarregarCatalogo = useCallback(async () => {
    setStatus((anterior) => ({ ...anterior, loading: true }))
    try {
      const [salas, usuarios] = await Promise.all([api.salas(), api.usuarios()])
      setSalasBrutas(Array.isArray(salas) ? salas : [])
      setUsuariosBrutos(Array.isArray(usuarios) ? usuarios : [])
      setStatus({ loading: false, error: null, carregado: true })
      setVersao((v) => v + 1)
    } catch (erro) {
      setStatus((anterior) => ({ ...anterior, loading: false, error: erro.message }))
    }
  }, [])

  useEffect(() => {
    recarregarCatalogo()
  }, [recarregarCatalogo])

  const setAtorId = useCallback((id) => {
    setAtorIdState(id)
    gravarLocal("ator_reservas", id)
  }, [])

  const notificarAlteracao = useCallback(() => {
    setVersao((v) => v + 1)
  }, [])

  const derivado = useMemo(() => {
    const salas = [...salasBrutas].sort((a, b) => {
      const ordemTipo = TIPOS_SALA.indexOf(a.tipo) - TIPOS_SALA.indexOf(b.tipo)
      if (ordemTipo !== 0) return ordemTipo
      return a.codigo.localeCompare(b.codigo, "pt-BR")
    })
    const usuarios = [...usuariosBrutos].sort((a, b) => a.nome.localeCompare(b.nome, "pt-BR"))
    return {
      salas,
      salaById: new Map(salas.map((s) => [s.id, s])),
      usuarios,
      usuarioById: new Map(usuarios.map((u) => [u.id, u])),
    }
  }, [salasBrutas, usuariosBrutos])

  let ator = derivado.usuarioById.get(atorId) || null
  if (!ator && derivado.usuarios.length > 0) {
    ator = derivado.usuarios[0]
  }

  const value = {
    ...derivado,
    ...status,
    versao,
    ator,
    setAtorId,
    refresh: recarregarCatalogo,
    notificarAlteracao,
  }

  return <DataCtx.Provider value={value}>{children}</DataCtx.Provider>
}

export const useData = () => useContext(DataCtx)

export function useAgora(ms = 30_000) {
  const [agora, setAgora] = useState(() => new Date())
  useEffect(() => {
    const timer = setInterval(() => setAgora(new Date()), ms)
    return () => clearInterval(timer)
  }, [ms])
  return agora
}

/** Executa uma chamada assíncrona sob demanda e recarrega quando `deps` mudam */
export function useCarregar(fn, deps) {
  const [estado, setEstado] = useState({ data: null, loading: true, error: null })
  const fnRef = useRef(fn)
  fnRef.current = fn

  useEffect(() => {
    let ativo = true
    setEstado((anterior) => ({ ...anterior, loading: true, error: null }))
    fnRef
      .current()
      .then((data) => {
        if (ativo) {
          setEstado({ data, loading: false, error: null })
        }
      })
      .catch((erro) => {
        if (ativo) {
          setEstado({ data: null, loading: false, error: erro.message })
        }
      })
    return () => {
      ativo = false
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, deps)

  return estado
}

const UICtx = createContext(null)

export function UIProvider({ children }) {
  const [painel, setPainel] = useState(null)
  const [modal, setModal] = useState(null)
  const [toasts, setToasts] = useState([])

  const toast = useCallback((msg, tipo = "ok") => {
    const id = Math.random().toString(36).slice(2)
    setToasts((lista) => [...lista, { id, msg, tipo }])
    if (tipo !== "erro") {
      setTimeout(() => {
        setToasts((lista) => lista.filter((item) => item.id !== id))
      }, 4500)
    }
  }, [])

  const value = useMemo(
    () => ({
      painel,
      modal,
      toasts,
      toast,
      fecharToast: (id) => setToasts((lista) => lista.filter((item) => item.id !== id)),
      abrirReserva: (reserva) => setPainel({ tipo: "reserva", reserva }),
      abrirSala: (id) => setPainel({ tipo: "sala", id }),
      abrirUsuario: (id) => setPainel({ tipo: "usuario", id }),
      fecharPainel: () => setPainel(null),
      novaReserva: (prefill = {}) => setModal({ tipo: "reserva", prefill }),
      fecharModal: () => setModal(null),
    }),
    [painel, modal, toasts, toast]
  )

  return <UICtx.Provider value={value}>{children}</UICtx.Provider>
}

export const useUI = () => useContext(UICtx)
