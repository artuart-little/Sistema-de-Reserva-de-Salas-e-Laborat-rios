import { useEffect, useRef, useState } from "react"
import { createPortal } from "react-dom"
import { X } from "lucide-react"
import { cn } from "@/lib/utils"
import { Button } from "./button"

function useEsc(onClose, ativo = true) {
  useEffect(() => {
    if (!ativo) return
    const h = (e) => e.key === "Escape" && onClose?.()
    window.addEventListener("keydown", h)
    return () => window.removeEventListener("keydown", h)
  }, [onClose, ativo])
}

/** painel lateral (direita) */
export function Sheet({ open, onClose, children, className }) {
  useEsc(onClose, open)
  if (!open) return null
  return createPortal(
    <div className="fixed inset-0 z-40">
      <div className="absolute inset-0 animate-fade-in bg-black/50 backdrop-blur-[2px]" onClick={onClose} />
      <aside
        role="dialog"
        aria-modal="true"
        className={cn(
          "absolute inset-y-2 right-2 flex w-[min(460px,calc(100vw-16px))] animate-slide-in flex-col overflow-hidden rounded-xl border bg-card shadow-2xl",
          className
        )}
      >
        <Button variant="ghost" size="icon-sm" onClick={onClose} className="absolute right-3 top-3 z-10" aria-label="Fechar">
          <X />
        </Button>
        <div className="scrollbar-thin flex-1 overflow-y-auto">{children}</div>
      </aside>
    </div>,
    document.body
  )
}

/** modal central */
export function Dialog({ open, onClose, title, description, children, className }) {
  useEsc(onClose, open)
  if (!open) return null
  return createPortal(
    <div className="fixed inset-0 z-50 flex items-start justify-center overflow-y-auto p-3 sm:items-center sm:p-6">
      <div className="fixed inset-0 animate-fade-in bg-black/55 backdrop-blur-[2px]" onClick={onClose} />
      <div
        role="dialog"
        aria-modal="true"
        className={cn("relative w-full max-w-lg animate-pop-in rounded-xl border bg-card shadow-2xl", className)}
      >
        <div className="flex items-start justify-between gap-4 border-b px-5 py-4">
          <div>
            <h2 className="text-[17px] font-semibold">{title}</h2>
            {description && <p className="mt-0.5 text-[13px] text-muted-foreground">{description}</p>}
          </div>
          <Button variant="ghost" size="icon-sm" onClick={onClose} aria-label="Fechar" className="-mr-1">
            <X />
          </Button>
        </div>
        {children}
      </div>
    </div>,
    document.body
  )
}

/** menu suspenso simples (fecha ao clicar fora) */
export function Menu({ trigger, children, align = "end", className }) {
  const [open, setOpen] = useState(false)
  const ref = useRef(null)
  useEsc(() => setOpen(false), open)
  useEffect(() => {
    if (!open) return
    const h = (e) => ref.current && !ref.current.contains(e.target) && setOpen(false)
    document.addEventListener("mousedown", h)
    return () => document.removeEventListener("mousedown", h)
  }, [open])
  return (
    <div ref={ref} className="relative">
      {trigger({ open, toggle: () => setOpen((o) => !o) })}
      {open && (
        <div
          className={cn(
            "absolute top-full z-30 mt-2 min-w-[220px] animate-pop-in rounded-xl border bg-card p-1.5 shadow-2xl",
            align === "end" ? "right-0" : "left-0",
            className
          )}
          onClick={(e) => e.target.closest("[data-fecha]") && setOpen(false)}
        >
          {children}
        </div>
      )}
    </div>
  )
}

export function MenuItem({ className, ...props }) {
  return (
    <button
      type="button"
      data-fecha
      className={cn(
        "flex w-full items-center gap-2.5 rounded-lg px-2.5 py-2 text-left text-sm hover:bg-muted disabled:opacity-50 [&_svg]:size-4 [&_svg]:text-muted-foreground",
        className
      )}
      {...props}
    />
  )
}
