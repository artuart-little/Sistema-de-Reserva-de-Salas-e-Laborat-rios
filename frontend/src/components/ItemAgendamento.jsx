import { cn } from "@/lib/utils"
import { Avatar } from "@/components/ui/avatar"
import { Badge } from "@/components/ui/badge"
import { codigoSala, statusVisualReserva, tipoInfo } from "@/lib/domain"
import { fmtDiaRelativo, fmtDuracao, fmtIntervalo } from "@/lib/format"

/** Linha compacta e clicável representando uma reserva (de v_agenda_dia ou v_reservas_usuario) */
export function ItemAgendamento({
  reserva,
  agora = new Date(),
  mostrarUsuario = true,
  onClick,
  className,
}) {
  const st = statusVisualReserva(reserva, agora)
  const info = tipoInfo(reserva.sala_tipo)
  const cancelada = reserva.status === "CANCELADA"

  return (
    <button
      type="button"
      onClick={onClick}
      className={cn(
        "group flex w-full items-center gap-3 rounded-lg px-2.5 py-2 text-left transition-colors hover:bg-muted",
        (reserva.status === "CONCLUIDA" || cancelada) && "opacity-75 hover:opacity-100",
        className
      )}
    >
      <span
        className={cn(
          "h-9 w-1 shrink-0 rounded-full",
          cancelada ? "bg-destructive/70" : info.line
        )}
      />
      {mostrarUsuario && (
        <Avatar
          usuario={{ id: reserva.usuario_id, nome: reserva.usuario_nome }}
          className="size-8"
        />
      )}
      <span className="min-w-0 flex-1">
        <span className={cn("block truncate text-sm font-medium", cancelada && "line-through")}>
          {codigoSala(reserva)} · {reserva.finalidade}
        </span>
        <span className="block truncate text-xs text-muted-foreground tabular">
          {fmtDiaRelativo(reserva.inicio, agora)} · {fmtIntervalo(reserva.inicio, reserva.fim)} (
          {fmtDuracao(reserva.inicio, reserva.fim)})
          {mostrarUsuario && reserva.usuario_nome ? ` · ${reserva.usuario_nome}` : ""}
        </span>
      </span>
      <Badge dot className={cn("shrink-0", st.cls)}>
        {st.label}
      </Badge>
    </button>
  )
}
