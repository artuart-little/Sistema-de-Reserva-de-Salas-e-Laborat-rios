import { cn } from "@/lib/utils"

/** seletor de duas ou mais opções exclusivas */
export function Segmented({ value, onChange, options, className, size = "default" }) {
  return (
    <div role="tablist" className={cn("inline-flex rounded-lg border bg-background/60 p-1", className)}>
      {options.map((o) => (
        <button
          key={o.value}
          type="button"
          role="tab"
          aria-selected={value === o.value}
          onClick={() => onChange(o.value)}
          className={cn(
            "inline-flex items-center gap-1.5 rounded-md font-medium transition-colors [&_svg]:size-3.5",
            size === "sm" ? "h-7 px-2.5 text-xs" : "h-8 px-3 text-[13px]",
            value === o.value ? "bg-muted text-foreground shadow-sm" : "text-muted-foreground hover:text-foreground"
          )}
        >
          {o.icon}
          {o.label}
          {o.count != null && <span className="text-[11px] text-muted-foreground tabular">{o.count}</span>}
        </button>
      ))}
    </div>
  )
}
