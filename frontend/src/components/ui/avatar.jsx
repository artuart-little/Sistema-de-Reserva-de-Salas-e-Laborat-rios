import { cn } from "@/lib/utils"
import { corAvatar, iniciais } from "@/lib/domain"

export function Avatar({ usuario, id, className, ring }) {
  return (
    <span
      className={cn(
        "relative inline-flex size-8 shrink-0 select-none items-center justify-center rounded-full text-[12px] font-semibold",
        corAvatar(usuario?.id ?? usuario?.usuario_id ?? id),
        className
      )}
    >
      {iniciais(usuario)}
      {ring && (
        <span
          className={cn(
            "absolute -bottom-0.5 -right-0.5 size-2.5 rounded-full border-2 border-card",
            ring === "on" ? "bg-success" : "bg-muted-foreground/60"
          )}
        />
      )}
    </span>
  )
}
