import { cn } from "@/lib/utils"
import { Input } from "./input"
import { Label } from "./label"

export function Field({ label, hint, error, children, className, htmlFor }) {
  return (
    <div className={cn("grid gap-1.5", className)}>
      {label && <Label htmlFor={htmlFor}>{label}</Label>}
      {children}
      {error ? (
        <p className="text-xs text-destructive">{error}</p>
      ) : (
        hint && <p className="text-xs text-muted-foreground">{hint}</p>
      )}
    </div>
  )
}

/**
 * Campo numérico que só aceita dígitos (sem sinal, vírgula ou "e") e
 * limita o valor a [min, max]. Guarda string para permitir apagar.
 */
export function NumberInput({ value, onChange, min = 0, max = 9999, className, ...props }) {
  function handle(e) {
    const digits = e.target.value.replace(/\D/g, "").slice(0, String(max).length)
    if (digits === "") return onChange("")
    onChange(String(Math.min(Number(digits), max)))
  }
  return (
    <Input
      inputMode="numeric"
      pattern="[0-9]*"
      autoComplete="off"
      value={value}
      onChange={handle}
      onBlur={() => value !== "" && Number(value) < min && onChange(String(min))}
      onKeyDown={(e) => {
        if (e.key === "ArrowUp" || e.key === "ArrowDown") {
          e.preventDefault()
          const n = (Number(value) || 0) + (e.key === "ArrowUp" ? 1 : -1)
          onChange(String(Math.max(min, Math.min(max, n))))
        }
      }}
      className={cn("tabular", className)}
      {...props}
    />
  )
}

/** Campo de texto que descarta caracteres fora de `permitido` (regex de 1 caractere). */
export function TextInput({ value, onChange, permitido, maxLength, ...props }) {
  function handle(e) {
    let v = e.target.value
    if (permitido) v = [...v].filter((c) => permitido.test(c)).join("")
    if (maxLength) v = v.slice(0, maxLength)
    onChange(v)
  }
  return <Input value={value} onChange={handle} maxLength={maxLength} {...props} />
}

export const SO_LETRAS = /[\p{L} '\-]/u
