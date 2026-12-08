import { useEffect, useMemo, useRef, useState } from "react"
import { ChevronDown, Plus } from "lucide-react"
import { cn } from "@/lib/utils"
import { TIPO, TIPOS_SALA, statusVisualReserva, tipoInfo } from "@/lib/domain"
import {
  HORA_MS,
  fmtDiaCurto,
  fmtDuracao,
  fmtHora,
  fmtIntervalo,
  horasDesde,
  inicioDoDia,
  mesmoDia,
} from "@/lib/format"

const COL_ESQ = 232
const HORA_MIN = 64

/**
 * Grade horária diária das salas alimentada por `v_agenda_dia`.
 * Clicar em uma barra abre os detalhes/cancelamento; clicar em um espaço livre
 * abre o formulário `criar_reserva` pré-preenchido com sala, data e horário.
 */
export function Gantt({
  dia,
  reservas,
  salas,
  agora,
  mostrarCanceladas,
  onSelect,
  onCriar,
  onAbrirSala,
}) {
  const [fechados, setFechados] = useState(() => new Set())
  const scrollRef = useRef(null)

  const ini = inicioDoDia(dia)

  const visiveis = useMemo(() => {
    const ocupadas = reservas.filter((r) => r.status !== "CANCELADA")
    if (!mostrarCanceladas) return ocupadas

    const resultado = [...ocupadas]
    const canceladasRecentesPrimeiro = reservas
      .filter((r) => r.status === "CANCELADA")
      .sort((a, b) => b.reserva_id - a.reserva_id)

    for (const canc of canceladasRecentesPrimeiro) {
      const temSobreposicao = resultado.some(
        (existente) =>
          existente.sala_id === canc.sala_id &&
          existente.inicio < canc.fim &&
          existente.fim > canc.inicio
      )
      if (!temSobreposicao) {
        resultado.push(canc)
      }
    }
    return resultado
  }, [reservas, mostrarCanceladas])

  // Faixa institucional 08:00–22:00 (14h úteis)
  const h0 = 8
  const h1 = 22
  const span = h1 - h0
  const horas = Array.from({ length: span }, (_, i) => h0 + i)
  const pct = (h) => ((h - h0) / span) * 100

  const hoje = mesmoDia(dia, agora)
  const agoraH = hoje ? horasDesde(agora, ini) : null
  const mostrarAgora = agoraH != null && agoraH >= h0 && agoraH <= h1

  const grupos = useMemo(() => {
    return TIPOS_SALA.map((tipo) => ({
      key: tipo,
      label: TIPO[tipo].plural,
      dot: TIPO[tipo].dot,
      linhas: salas
        .filter((s) => s.tipo === tipo)
        .map((s) => ({
          key: `s${s.id}`,
          id: s.id,
          sala: s,
          reservas: visiveis.filter((r) => r.sala_id === s.id),
        })),
    })).filter((g) => g.linhas.length > 0)
  }, [salas, visiveis])

  useEffect(() => {
    const el = scrollRef.current
    if (!el) return
    if (mostrarAgora) {
      const trilha = el.scrollWidth - COL_ESQ
      el.scrollLeft = Math.max(0, ((agoraH - 1.5 - h0) / span) * trilha)
    } else {
      el.scrollLeft = 0
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [ini.getTime()])

  const toggleGrupo = (chave) => {
    setFechados((anterior) => {
      const proximo = new Set(anterior)
      if (proximo.has(chave)) {
        proximo.delete(chave)
      } else {
        proximo.add(chave)
      }
      return proximo
    })
  }

  const linhaAgora = mostrarAgora && (
    <div
      className="pointer-events-none absolute inset-y-0 z-[2] w-px bg-foreground/80"
      style={{ left: `${pct(agoraH)}%` }}
    />
  )

  const gradeBg = {
    backgroundImage: "linear-gradient(to right, hsl(var(--border) / .7) 1px, transparent 1px)",
    backgroundSize: `${100 / span}% 100%`,
  }

  return (
    <div className="relative">
      <div ref={scrollRef} className="scrollbar-thin overflow-x-auto">
        <div style={{ minWidth: COL_ESQ + span * HORA_MIN }}>
          {/* Cabeçalho de horas */}
          <div className="flex h-9 border-b text-xs text-muted-foreground">
            <div
              className="sticky left-0 z-10 flex shrink-0 items-center border-r bg-card px-4 font-medium"
              style={{ width: COL_ESQ }}
            >
              Sala (08h–22h)
            </div>
            <div className="relative flex flex-1">
              {horas.map((h) => (
                <div
                  key={h}
                  className={cn(
                    "flex flex-1 items-center pl-2 tabular",
                    hoje && Math.floor(agoraH) === h && "font-semibold text-foreground"
                  )}
                >
                  {String(h).padStart(2, "0")}h
                </div>
              ))}
              {mostrarAgora && (
                <div
                  className="absolute bottom-0 z-[3] -translate-x-1/2 translate-y-1/2 rounded-full bg-foreground px-1.5 py-px text-[10px] font-semibold text-background tabular"
                  style={{ left: `${pct(agoraH)}%` }}
                >
                  {fmtHora(agora)}
                </div>
              )}
            </div>
          </div>

          {grupos.length === 0 && (
            <div className="px-4 py-10 text-center text-sm text-muted-foreground">
              Nenhuma sala ativa encontrada.
            </div>
          )}

          {grupos.map((g) => {
            const aberto = !fechados.has(g.key)
            return (
              <div key={g.key}>
                <div className="flex h-11 border-b bg-muted/40">
                  <button
                    type="button"
                    onClick={() => toggleGrupo(g.key)}
                    className="sticky left-0 z-10 flex shrink-0 items-center gap-2 border-r bg-card px-3 text-left text-sm font-semibold shadow-[inset_0_0_0_999px_hsl(var(--muted)/.4)]"
                    style={{ width: COL_ESQ }}
                  >
                    <ChevronDown
                      className={cn(
                        "size-4 text-muted-foreground transition-transform",
                        !aberto && "-rotate-90"
                      )}
                    />
                    <span className={cn("size-2 rounded-[3px]", g.dot)} />
                    <span className="truncate">{g.label}</span>
                    <span className="ml-auto text-xs font-medium text-muted-foreground tabular">
                      {g.linhas.length}
                    </span>
                  </button>
                  <div className="relative flex flex-1 items-center gap-1 px-0.5">
                    {horas.map((h) => {
                      const a0 = new Date(ini.getTime() + h * HORA_MS)
                      const a1 = new Date(a0.getTime() + HORA_MS)
                      const ocupadas = g.linhas.filter((l) =>
                        l.reservas.some((r) => r.status !== "CANCELADA" && r.inicio < a1 && r.fim > a0)
                      ).length
                      const total = g.linhas.length
                      return (
                        <div
                          key={h}
                          title={`${String(h).padStart(2, "0")}h · ${ocupadas} de ${total} salas ocupadas`}
                          className={cn(
                            "flex h-7 flex-1 items-center justify-center rounded-md text-[11px] font-semibold tabular",
                            ocupadas === 0
                              ? "bg-foreground/[.04] text-muted-foreground/60"
                              : ocupadas === total
                                ? "bg-destructive/20 text-destructive"
                                : "bg-success/15 text-success"
                          )}
                        >
                          {ocupadas}/{total}
                        </div>
                      )
                    })}
                    {linhaAgora}
                  </div>
                </div>

                {aberto &&
                  g.linhas.map((l) => (
                    <LinhaSala
                      key={l.key}
                      linha={l}
                      ini={ini}
                      h0={h0}
                      h1={h1}
                      pct={pct}
                      agora={agora}
                      gradeBg={gradeBg}
                      linhaAgora={linhaAgora}
                      onSelect={onSelect}
                      onCriar={onCriar}
                      onAbrirSala={onAbrirSala}
                    />
                  ))}
              </div>
            )
          })}
        </div>
      </div>

      {visiveis.length === 0 && grupos.length > 0 && (
        <div className="border-t bg-muted/20 px-4 py-3 text-center text-xs text-muted-foreground">
          Nenhuma reserva registrada para <b>{fmtDiaCurto(dia)}</b>. Clique em qualquer faixa livre acima para agendar.
        </div>
      )}
    </div>
  )
}

function LinhaSala({ linha, ini, h0, h1, pct, agora, gradeBg, linhaAgora, onSelect, onCriar, onAbrirSala }) {
  const [fantasma, setFantasma] = useState(null)
  const span = h1 - h0
  const infoSala = tipoInfo(linha.sala.tipo)

  function slotDoMouse(e) {
    const rect = e.currentTarget.getBoundingClientRect()
    const h = h0 + ((e.clientX - rect.left) / rect.width) * span
    const slot = Math.max(h0, Math.min(Math.floor(h * 2) / 2, h1 - 1))
    const inicio = new Date(ini.getTime() + slot * HORA_MS)
    return { slot, inicio }
  }

  return (
    <div className="flex h-12 border-b border-border/60">
      <button
        type="button"
        onClick={() => onAbrirSala(linha.id)}
        className="sticky left-0 z-10 flex shrink-0 items-center gap-2.5 border-r bg-card px-3.5 text-left text-sm hover:bg-muted"
        style={{ width: COL_ESQ }}
      >
        <span
          className={cn(
            "flex size-7 shrink-0 items-center justify-center rounded-md text-[10px] font-bold",
            infoSala.soft
          )}
        >
          {infoSala.sigla}
        </span>
        <span className="min-w-0 flex-1">
          <span className="block truncate text-[13px] font-medium leading-tight">{linha.sala.codigo}</span>
          <span className="block truncate text-[11px] text-muted-foreground leading-tight">
            {linha.sala.capacidade} lug. · {linha.sala.bloco}
          </span>
        </span>
        {linha.reservas.length > 0 && (
          <span className="text-xs text-muted-foreground tabular">{linha.reservas.length}</span>
        )}
      </button>

      <div
        className="relative flex-1 cursor-default"
        style={gradeBg}
        onMouseMove={(e) => {
          if (e.target !== e.currentTarget) {
            setFantasma(null)
            return
          }
          const s = slotDoMouse(e)
          setFantasma(s.slot)
        }}
        onMouseLeave={() => setFantasma(null)}
        onClick={(e) => {
          if (e.target !== e.currentTarget) return
          const s = slotDoMouse(e)
          onCriar({ sala_id: linha.id, inicio: s.inicio })
        }}
      >
        {fantasma != null && (
          <div
            className="pointer-events-none absolute inset-y-[6px] flex items-center gap-1 rounded-md border border-dashed border-primary/60 bg-primary/5 px-2 text-[11px] font-semibold text-primary"
            style={{
              left: `${pct(fantasma)}%`,
              width: `${pct(Math.min(fantasma + 2, h1)) - pct(fantasma)}%`,
            }}
          >
            <Plus className="size-3" />
            {String(Math.floor(fantasma)).padStart(2, "0")}:{fantasma % 1 ? "30" : "00"}
          </div>
        )}

        {linha.reservas.map((r) => {
          const s = Math.max(h0, horasDesde(r.inicio, ini))
          const e = Math.min(h1, horasDesde(r.fim, ini))
          if (e <= s) return null
          const st = statusVisualReserva(r, agora)
          const info = tipoInfo(r.sala_tipo || linha.sala.tipo)
          const cancelada = r.status === "CANCELADA"
          return (
            <button
              key={r.reserva_id}
              type="button"
              onClick={() => onSelect(r)}
              title={`${r.hora_inicio}–${r.hora_fim} · ${r.usuario_nome} · ${r.finalidade}`}
              className={cn(
                "absolute inset-y-[6px] z-[1] flex min-w-0 flex-col justify-center overflow-hidden rounded-md border px-2 text-left transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring",
                cancelada
                  ? "border-destructive/40 bg-destructive/10 text-destructive opacity-70"
                  : info.bar,
                r.status === "CONCLUIDA" && "opacity-60 hover:opacity-90",
                st.key === "AGORA" && "ring-1 ring-foreground/40"
              )}
              style={{ left: `${pct(s)}%`, width: `${pct(e) - pct(s)}%` }}
            >
              <span
                className={cn(
                  "flex items-center gap-1.5 truncate text-[12px] font-semibold leading-tight tabular",
                  cancelada && "line-through"
                )}
              >
                {st.key === "AGORA" && (
                  <span className="size-1.5 shrink-0 animate-pulse rounded-full bg-success" />
                )}
                {fmtIntervalo(r.inicio, r.fim)}
              </span>
              <span className="truncate text-[11px] leading-tight text-muted-foreground">
                {r.usuario_nome} · {fmtDuracao(r.inicio, r.fim)}
              </span>
            </button>
          )
        })}
        {linhaAgora}
      </div>
    </div>
  )
}
