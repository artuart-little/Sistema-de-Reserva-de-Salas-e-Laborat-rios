import { useEffect } from "react"
import { CircleAlert, Check, Info, X } from "lucide-react"
import { cn } from "@/lib/utils"
import { useUI } from "@/lib/store"
import { Button } from "@/components/ui/button"

export function Toaster() {
  const { toasts, fecharToast } = useUI()
  const erro = toasts.filter((t) => t.tipo === "erro").at(-1) // o mais recente
  const comuns = toasts.filter((t) => t.tipo !== "erro")

  useEffect(() => {
    if (!erro) return
    const onKey = (e) => e.key === "Escape" && fecharToast(erro.id)
    window.addEventListener("keydown", onKey)
    return () => window.removeEventListener("keydown", onKey)
  }, [erro, fecharToast])

  return (
    <>
      {/* retorno success:false -> popup vermelho no centro, fundo preto desfocado */}
      {erro && (
        <div className="fixed inset-0 z-[90] flex items-center justify-center p-4">
          <div className="fixed inset-0 animate-fade-in bg-black/70 backdrop-blur-sm" onClick={() => fecharToast(erro.id)} />
          <div
            role="alertdialog"
            aria-modal="true"
            className="relative w-full max-w-sm animate-pop-in rounded-2xl border border-destructive bg-destructive p-6 text-center text-destructive-foreground shadow-2xl"
          >
            <span className="mx-auto flex size-12 items-center justify-center rounded-full bg-white/20">
              <CircleAlert className="size-7" />
            </span>
            <p className="mt-4 text-base font-semibold leading-snug">{erro.msg}</p>
            <Button autoFocus onClick={() => fecharToast(erro.id)} className="mt-5 w-full bg-white text-destructive hover:bg-white/90">
              Entendi
            </Button>
          </div>
        </div>
      )}

      <div className="pointer-events-none fixed bottom-4 right-4 z-[60] flex w-[min(380px,calc(100vw-32px))] flex-col gap-2">
        {comuns.map((t) => (
          <div
            key={t.id}
            role="status"
            className={cn(
              "pointer-events-auto flex animate-pop-in items-start gap-3 rounded-xl border bg-card p-3.5 text-sm shadow-2xl",
              t.tipo === "info" && "border-info/50 border-l-4 border-l-info"
            )}
          >
            <span
              className={cn(
                "mt-0.5 flex size-5 shrink-0 items-center justify-center rounded-full [&_svg]:size-3.5",
                t.tipo === "info" ? "bg-info/15 text-info" : "bg-success/15 text-success"
              )}
            >
              {t.tipo === "info" ? <Info /> : <Check />}
            </span>
            <p className="flex-1 leading-snug">{t.msg}</p>
            <button onClick={() => fecharToast(t.id)} className="text-muted-foreground hover:text-foreground" aria-label="Fechar">
              <X className="size-4" />
            </button>
          </div>
        ))}
      </div>
    </>
  )
}
