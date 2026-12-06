import * as React from "react"
import { cn } from "@/lib/utils"

export const campoCls =
  "flex h-10 w-full rounded-lg border border-input bg-background/60 px-3 text-sm placeholder:text-muted-foreground/70 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/50 focus-visible:border-ring/60 disabled:cursor-not-allowed disabled:opacity-50 aria-[invalid=true]:border-destructive/70"

const Input = React.forwardRef(({ className, type, ...props }, ref) => (
  <input type={type} ref={ref} className={cn(campoCls, className)} {...props} />
))
Input.displayName = "Input"

export { Input }
