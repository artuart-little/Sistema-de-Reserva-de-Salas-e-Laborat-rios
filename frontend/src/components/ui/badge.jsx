import { cn } from "@/lib/utils"

export function Badge({ className, dot, children, ...props }) {
  return (
    <span
      className={cn(
        "inline-flex items-center gap-1.5 whitespace-nowrap rounded-md px-2 py-0.5 text-[11.5px] font-semibold",
        className
      )}
      {...props}
    >
      {dot && <span className="size-1.5 rounded-[2px] bg-current" />}
      {children}
    </span>
  )
}
