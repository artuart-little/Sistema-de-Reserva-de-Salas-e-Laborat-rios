import { useState } from "react"
import { Ban, CalendarPlus, ChevronRight, UserCheck } from "lucide-react"
import { api } from "@/api"
import { cn } from "@/lib/utils"
import { ItemAgendamento } from "@/components/ItemAgendamento"
import { Avatar } from "@/components/ui/avatar"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { Sheet } from "@/components/ui/overlay"
import { Aviso, Rodape } from "@/components/forms/comum"
import {
  cargoInfo,
  comDatasReserva,
  ehGestor,
  nomeSala,
  nomeUsuario,
  primeiroNome,
  statusVisualReserva,
  tipoInfo,
} from "@/lib/domain"
import { fmtDiaLongo, fmtDuracao, fmtIntervalo } from "@/lib/format"
import { useAgora, useCarregar, useData, useUI } from "@/lib/store"

export function Paineis() {
  const ui = useUI()
  const p = ui.painel

  return (
    <Sheet open={!!p} onClose={ui.fecharPainel}>
      {p?.tipo === "reserva" && (
        <PainelReserva key={`r${p.reserva.id_agendamento}`} reservaInicial={p.reserva} />
      )}
      {p?.tipo === "usuario" && <PainelUsuario key={`u${p.id}`} id={p.id} />}
      {p?.tipo === "sala" && <PainelSala key={`s${p.id}`} id={p.id} />}
    </Sheet>
  )
}

function Secao({ titulo, children, className, extra }) {
  return (
    <section className={cn("border-t px-5 py-4", className)}>
      <div className="mb-2 flex items-center justify-between">
        <h3 className="text-xs font-semibold uppercase tracking-wider text-muted-foreground">
          {titulo}
        </h3>
        {extra}
      </div>
      {children}
    </section>
  )
}

function Linha({ rotulo, children }) {
  return (
    <div className="flex items-center justify-between gap-4 py-1.5 text-sm">
      <dt className="text-muted-foreground">{rotulo}</dt>
      <dd className="text-right font-medium tabular">{children}</dd>
    </div>
  )
}

function Carregando() {
  return <div className="h-24 animate-pulse rounded-lg bg-muted/60" />
}

// ---------------------------------------------------------------------------
// Painel da Reserva (Detalhes + Funcionalidade 3: cancel_agendamento)
// ---------------------------------------------------------------------------
function PainelReserva({ reservaInicial }) {
  const { salaById, usuarioById, ator, notificarAlteracao } = useData()
  const ui = useUI()
  const agora = useAgora()

  const [reserva, setReserva] = useState(reservaInicial)
  const [cancelando, setCancelando] = useState(false)

  const sala = salaById.get(reserva.id_sala)
  const usuario = usuarioById.get(reserva.id_user)
  const infoSala = tipoInfo(reserva.tipo_sala)
  const st = statusVisualReserva(reserva, agora)

  async function executarCancelamento(e) {
    e.preventDefault()
    if (!ator) {
      ui.toast("Selecione um usuário em 'Atuando como' no topo da tela.", "erro")
      return
    }

    // Não valida permissão nem status em JavaScript: envia direto ao PostgreSQL
    // para que cancel_agendamento(...) retorne o RAISE EXCEPTION em português.
    setCancelando(true)
    try {
      const resultado = await api.cancelarReserva(reserva.id_agendamento, { id_user: ator.id })
      setReserva((anterior) => ({ ...anterior, status: resultado.status }))
      ui.toast(`Reserva #${resultado.id_agendamento} (${nomeSala(reserva)}) cancelada com sucesso.`)
      notificarAlteracao()
    } catch (erro) {
      ui.toast(erro.message, "erro")
    } finally {
      setCancelando(false)
    }
  }

  return (
    <>
      <div className="relative overflow-hidden px-5 pb-5 pt-5">
        <div className={cn("absolute inset-x-0 top-0 h-1", infoSala.line)} />
        <p className="text-xs text-muted-foreground">Reserva #{reserva.id_agendamento}</p>
        <div className="mt-1 flex flex-wrap items-center gap-2">
          <h2 className="text-2xl font-semibold tracking-tight tabular">
            {fmtIntervalo(reserva.inicio, reserva.fim)}
          </h2>
          <Badge dot className={st.cls}>
            {st.label}
          </Badge>
        </div>
        <p className="mt-0.5 text-sm text-muted-foreground first-letter:uppercase">
          {fmtDiaLongo(reserva.inicio)}
        </p>
      </div>

      <Secao titulo="Titular da reserva">
        <button
          type="button"
          onClick={() => ui.abrirUsuario(reserva.id_user)}
          className="flex w-full items-center gap-3 rounded-xl border bg-background/40 p-3 text-left hover:bg-muted"
        >
          <Avatar
            usuario={usuario || { id: reserva.id_user, nome: reserva.usuario }}
            className="size-11 text-sm"
          />
          <span className="min-w-0 flex-1">
            <span className="block truncate font-semibold">
              {reserva.usuario || nomeUsuario(usuario)}
            </span>
            <span className="block text-xs text-muted-foreground">
              #{reserva.id_user} · {cargoInfo(usuario?.cargo).label}
            </span>
          </span>
          <ChevronRight className="size-4 text-muted-foreground" />
        </button>
      </Secao>

      <Secao titulo="Detalhes da reserva">
        <dl>
          <Linha rotulo="Sala">
            <button
              type="button"
              onClick={() => ui.abrirSala(reserva.id_sala)}
              className="inline-flex items-center gap-1.5 hover:underline"
            >
              <span className={cn("size-2 rounded-[3px]", infoSala.dot)} />
              {nomeSala(reserva)}
            </button>
          </Linha>
          <Linha rotulo="Capacidade">{sala ? `${sala.capacidade} lugares` : "—"}</Linha>
          <Linha rotulo="Horário">{fmtIntervalo(reserva.inicio, reserva.fim)}</Linha>
          <Linha rotulo="Duração">{fmtDuracao(reserva.inicio, reserva.fim)}</Linha>
        </dl>
      </Secao>

      <Secao titulo="Cancelar reserva">
        <form onSubmit={executarCancelamento} noValidate className="space-y-3">
          <Aviso>
            Solicitante atual: <b>{ator ? ator.nome : "nenhum"}</b> (#{ator?.id} ·{" "}
            {cargoInfo(ator?.cargo).label}). O PostgreSQL valida se é o dono ou ADMIN/MODERADOR, o status e se a reserva ainda não começou.
          </Aviso>
          <div className="-mx-5 -mb-4 pt-1">
            <Rodape funcao="cancel_agendamento()">
              <Button type="submit" variant="destructive" size="sm" disabled={cancelando}>
                <Ban /> {cancelando ? "Cancelando…" : "Cancelar reserva"}
              </Button>
            </Rodape>
          </div>
        </form>
      </Secao>
    </>
  )
}

// ---------------------------------------------------------------------------
// Painel do Usuário (lê v_reservas_usuario)
// ---------------------------------------------------------------------------
function PainelUsuario({ id }) {
  const { usuarioById, ator, setAtorId, versao } = useData()
  const ui = useUI()
  const agora = useAgora()
  const usuario = usuarioById.get(id)

  const { data, loading, error } = useCarregar(() => api.reservasUsuario(id), [id, versao])
  const lista = comDatasReserva(data)
  const futurasAtivas = lista.filter((r) => r.status === "ATIVO" && r.inicio > agora)
  const infoPerfil = cargoInfo(usuario?.cargo)

  return (
    <>
      <div className="px-5 pb-5 pt-6">
        <Avatar
          usuario={usuario || { id, nome: `Usuário #${id}` }}
          className="size-16 text-xl"
          ring={ehGestor(usuario) ? "on" : "off"}
        />
        <h2 className="mt-3 text-2xl font-semibold tracking-tight">
          {usuario ? usuario.nome : `Usuário #${id}`}
        </h2>
        <div className="mt-1 flex flex-wrap items-center gap-2 text-sm text-muted-foreground">
          <span>#{id}</span>
          <Badge className={infoPerfil.cls}>{infoPerfil.label}</Badge>
        </div>

        <div className="mt-4 grid grid-cols-2 gap-2">
          <div className="rounded-xl border bg-background/40 px-3 py-2.5">
            <p className="text-xs text-muted-foreground">Ativas futuras</p>
            <p className="text-xl font-semibold tabular">
              {loading && !data ? "–" : futurasAtivas.length}
            </p>
          </div>
          <div className="rounded-xl border bg-background/40 px-3 py-2.5">
            <p className="text-xs text-muted-foreground">Recentes carregadas</p>
            <p className="text-xl font-semibold tabular">
              {loading && !data ? "–" : lista.length}
            </p>
          </div>
        </div>

        <div className="mt-3 flex flex-wrap gap-2">
          <Button size="sm" onClick={() => ui.novaReserva({ id_user: id })}>
            <CalendarPlus /> Reservar para {primeiroNome(usuario)}
          </Button>
          {ator?.id !== id && (
            <Button size="sm" variant="outline" onClick={() => setAtorId(id)}>
              <UserCheck /> Atuar como
            </Button>
          )}
        </div>
      </div>

      <Secao titulo="Últimas reservas (v_reservas_usuario)">
        {error && <p className="text-sm text-destructive">{error}</p>}
        {!error && loading && !data && <Carregando />}
        {!error && !loading && lista.length === 0 && (
          <p className="text-sm text-muted-foreground">Nenhuma reserva encontrada.</p>
        )}
        {!error && lista.length > 0 && (
          <div className="-mx-1 space-y-0.5">
            {lista.map((r) => (
              <ItemAgendamento
                key={r.id_agendamento}
                reserva={r}
                agora={agora}
                mostrarUsuario={false}
                onClick={() => ui.abrirReserva(r)}
              />
            ))}
          </div>
        )}
      </Secao>
    </>
  )
}

// ---------------------------------------------------------------------------
// Painel da Sala (dados de view_all_sala)
// ---------------------------------------------------------------------------
function PainelSala({ id }) {
  const { salaById } = useData()
  const ui = useUI()
  const sala = salaById.get(id)
  if (!sala) {
    return <p className="p-6 text-sm text-muted-foreground">Sala não encontrada.</p>
  }

  const info = tipoInfo(sala.tipo_sala)

  return (
    <>
      <div className="px-5 pb-5 pt-6">
        <span
          className={cn(
            "flex size-16 items-center justify-center rounded-2xl text-xl font-bold",
            info.soft
          )}
        >
          {info.sigla}
        </span>
        <h2 className="mt-3 text-2xl font-semibold tracking-tight">{nomeSala(sala)}</h2>
        <p className="mt-1 text-sm text-muted-foreground">#{sala.id_sala}</p>

        <dl className="mt-4 rounded-xl border bg-background/40 px-3.5 py-1.5">
          <Linha rotulo="Tipo">{info.label}</Linha>
          <Linha rotulo="Capacidade máxima">{sala.capacidade} pessoas</Linha>
        </dl>

        <div className="mt-4">
          <Button size="sm" onClick={() => ui.novaReserva({ id_sala: sala.id_sala })}>
            <CalendarPlus /> Reservar esta sala
          </Button>
        </div>
      </div>
    </>
  )
}
