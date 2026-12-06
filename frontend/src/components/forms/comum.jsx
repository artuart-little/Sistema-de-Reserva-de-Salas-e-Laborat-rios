import { CircleAlert, Info } from "lucide-react"
import { cn } from "@/lib/utils"

export function Aviso({ tipo = "info", children, className }) {
  const Icon = tipo === "erro" ? CircleAlert : Info
  return (
    <p
      className={cn(
        "flex items-start gap-2 rounded-lg px-3 py-2 text-[13px]",
        tipo === "erro"
          ? "bg-destructive/10 text-destructive"
          : "border border-info/40 border-l-4 border-l-info bg-info/10 font-medium text-info",
        className
      )}
    >
      <Icon className="mt-0.5 size-4 shrink-0" />
      <span>{children}</span>
    </p>
  )
}

/** Rodapé didático exibindo qual função ou view do PostgreSQL está sendo chamada */
export function Rodape({ funcao, children }) {
  return (
    <div className="flex flex-wrap items-center justify-between gap-3 border-t bg-muted/30 px-5 py-3">
      <span className="text-xs text-muted-foreground">
        chama <code className="rounded bg-muted px-1 py-0.5 text-foreground/80">{funcao}</code>
      </span>
      <div className="ml-auto flex gap-2">{children}</div>
    </div>
  )
}
