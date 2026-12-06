import { useEffect, useState } from "react"
import { NavLink, useLocation } from "react-router-dom"
import {
  BarChart3,
  CalendarPlus,
  CalendarRange,
  Check,
  ChevronDown,
  ChevronRight,
  CircleAlert,
  LayoutGrid,
  Moon,
  RefreshCw,
  Sun,
} from "lucide-react"
import { cn } from "@/lib/utils"
import { nomeUsuario, perfilInfo, primeiroNome } from "@/lib/domain"
import { useData, useUI } from "@/lib/store"
import { Avatar } from "@/components/ui/avatar"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { Menu, MenuItem } from "@/components/ui/overlay"

export const ROTAS = [
  { to: "/", label: "Agenda do Dia", icon: LayoutGrid },
  { to: "/ocupacao", label: "Ocupação Mensal", icon: BarChart3 },
]

function useTema() {
  const [escuro, setEscuro] = useState(() => document.documentElement.classList.contains("dark"))
  useEffect(() => {
    document.documentElement.classList.toggle("dark", escuro)
    try {
      localStorage.setItem("tema", escuro ? "escuro" : "claro")
    } catch {
      /* ignore */
    }
  }, [escuro])
  return [escuro, () => setEscuro((anterior) => !anterior)]
}

export function Sidebar() {
  const { ator } = useData()
  const ui = useUI()

  return (
    <aside className="fixed inset-y-3 left-3 z-20 hidden w-[72px] flex-col items-center rounded-2xl border bg-surface py-3 md:flex">
      <NavLink
        to="/"
        className="flex size-11 items-center justify-center rounded-xl bg-primary text-primary-foreground shadow-[0_6px_20px_-6px_hsl(var(--primary)/.8)]"
        title="Sistema de Reserva de Salas"
      >
        <CalendarRange className="size-5" />
      </NavLink>
      <div className="my-4 h-px w-8 bg-border" />
      <nav className="flex flex-col gap-2">
        {ROTAS.map(({ to, label, icon: Icon }) => (
          <NavLink
            key={to}
            to={to}
            end={to === "/"}
            title={label}
            className={({ isActive }) =>
              cn(
                "flex size-11 items-center justify-center rounded-xl transition-colors",
                isActive
                  ? "bg-primary/90 text-primary-foreground"
                  : "text-muted-foreground hover:bg-muted hover:text-foreground"
              )
            }
          >
            <Icon className="size-5" />
          </NavLink>
        ))}
      </nav>
      <div className="my-4 h-px w-8 bg-border" />
      <button
        type="button"
        title="Nova reserva"
        onClick={() => ui.novaReserva()}
        className="flex size-11 items-center justify-center rounded-xl text-muted-foreground hover:bg-muted hover:text-foreground"
      >
        <CalendarPlus className="size-5" />
      </button>
      <div className="mt-auto">
        {ator && (
          <button
            type="button"
            onClick={() => ui.abrirUsuario(ator.id)}
            title={`Atuando como ${nomeUsuario(ator)}`}
          >
            <Avatar
              usuario={ator}
              ring={ator.perfil === "COORDENADOR" ? "on" : "off"}
              className="size-10 text-[13px]"
            />
          </button>
        )}
      </div>
    </aside>
  )
}

export function MobileNav() {
  const ui = useUI()
  return (
    <nav className="fixed inset-x-3 bottom-3 z-20 flex items-center justify-around rounded-2xl border bg-surface/95 p-1.5 backdrop-blur md:hidden">
      {ROTAS.map(({ to, label, icon: Icon }) => (
        <NavLink
          key={to}
          to={to}
          end={to === "/"}
          className={({ isActive }) =>
            cn(
              "flex flex-1 flex-col items-center gap-0.5 rounded-xl py-1.5 text-[11px]",
              isActive ? "bg-primary text-primary-foreground" : "text-muted-foreground"
            )
          }
        >
          <Icon className="size-5" />
          <span className="truncate">{label.split(" ")[0]}</span>
        </NavLink>
      ))}
      <button
        type="button"
        onClick={() => ui.novaReserva()}
        className="flex flex-1 flex-col items-center gap-0.5 py-1.5 text-[11px] text-muted-foreground"
      >
        <CalendarPlus className="size-5" /> Reservar
      </button>
    </nav>
  )
}

export function Topbar() {
  const { pathname } = useLocation()
  const { loading, refresh } = useData()
  const ui = useUI()
  const [escuro, alternarTema] = useTema()

  let atual = ROTAS[0]
  for (const rota of ROTAS) {
    if (rota.to === "/" ? pathname === "/" : pathname.startsWith(rota.to)) {
      atual = rota
      break
    }
  }

  return (
    <header className="flex flex-wrap items-center gap-3 px-4 pb-2 pt-5 md:px-8">
      <div className="flex items-center gap-2 text-sm text-muted-foreground">
        <span>Reserva de Salas</span>
        <ChevronRight className="size-4" />
        <span className="font-medium text-foreground">{atual.label}</span>
      </div>
      <div className="ml-auto flex items-center gap-2">
        <SeletorAtor />
        <Button
          variant="outline"
          size="icon"
          onClick={refresh}
          title="Recarregar dados"
          aria-label="Recarregar dados"
        >
          <RefreshCw className={cn(loading && "animate-spin")} />
        </Button>
        <Button
          variant="outline"
          size="icon"
          onClick={alternarTema}
          title="Alternar tema"
          aria-label="Alternar tema"
        >
          {escuro ? <Sun /> : <Moon />}
        </Button>
        <Button onClick={() => ui.novaReserva()}>
          <CalendarPlus /> <span className="hidden sm:inline">Nova reserva</span>
        </Button>
      </div>
    </header>
  )
}

/** Seletor de demonstração: define qual `usuario_id` (de v_usuarios) está operando */
function SeletorAtor() {
  const { usuarios, ator, setAtorId } = useData()
  if (!ator) return null

  const ehCoordenador = ator.perfil === "COORDENADOR"

  return (
    <Menu
      trigger={({ toggle, open }) => (
        <button
          type="button"
          onClick={toggle}
          className={cn(
            "flex h-10 items-center gap-2 rounded-full border bg-card pl-1.5 pr-3 text-[13px] hover:bg-muted",
            open && "bg-muted"
          )}
        >
          <Avatar usuario={ator} className="size-7 text-[11px]" />
          <span className="hidden text-muted-foreground sm:inline">Atuando como</span>
          <b className="font-semibold">{primeiroNome(ator)}</b>
          <span
            className={cn(
              "size-2 rounded-full",
              ehCoordenador ? "bg-success" : "bg-muted-foreground/60"
            )}
          />
          <ChevronDown className="size-4 text-muted-foreground" />
        </button>
      )}
      className="w-80"
    >
      <p className="px-2.5 pb-1.5 pt-1 text-xs text-muted-foreground">
        Usuário ativo nos testes (lido de <code>v_usuarios</code>). Coordenadores podem cancelar reservas de terceiros.
      </p>
      <div className="scrollbar-thin max-h-80 overflow-y-auto">
        {usuarios.map((u) => {
          const infoPerfil = perfilInfo(u.perfil)
          return (
            <MenuItem key={u.id} onClick={() => setAtorId(u.id)}>
              <Avatar usuario={u} className="size-7 text-[11px]" />
              <span className="flex-1 truncate">
                {u.nome} <span className="text-xs text-muted-foreground">#{u.id}</span>
              </span>
              <Badge className={infoPerfil.cls}>{infoPerfil.label}</Badge>
              {u.id === ator.id && <Check className="!text-primary" />}
            </MenuItem>
          )
        })}
      </div>
    </Menu>
  )
}

export function Cabecalho({ titulo, children, acoes }) {
  return (
    <div className="mb-6 mt-4 flex flex-wrap items-end justify-between gap-4">
      <div className="min-w-0">
        <h1 className="text-[32px] font-semibold leading-[1.1] tracking-tight sm:text-[38px]">
          {titulo}
        </h1>
        {children && (
          <p className="mt-2 max-w-2xl text-[15px] leading-relaxed text-muted-foreground">
            {children}
          </p>
        )}
      </div>
      {acoes && <div className="flex flex-wrap gap-2">{acoes}</div>}
    </div>
  )
}

export function EstadoCarregando() {
  return (
    <div className="mt-4 animate-pulse space-y-4">
      <div className="h-11 w-80 rounded-lg bg-muted" />
      <div className="h-4 w-[28rem] max-w-full rounded bg-muted" />
      <div className="grid gap-5 xl:grid-cols-[1fr_340px]">
        <div className="h-[460px] rounded-xl bg-muted/60" />
        <div className="h-[460px] rounded-xl bg-muted/60" />
      </div>
    </div>
  )
}

export function EstadoErro({ msg, onRetry }) {
  return (
    <div className="mx-auto mt-16 max-w-md rounded-xl border bg-card p-6 text-center">
      <span className="mx-auto flex size-10 items-center justify-center rounded-full bg-destructive/15 text-destructive">
        <CircleAlert className="size-5" />
      </span>
      <h2 className="mt-3 font-semibold">Não foi possível carregar os dados</h2>
      <p className="mt-1 text-sm text-muted-foreground">{msg}</p>
      <p className="mt-3 text-xs text-muted-foreground">
        Confira se o PostgreSQL (Docker) e a API FastAPI (<code>uvicorn backend.main:app</code>) estão em execução.
      </p>
      <Button className="mt-4" variant="outline" onClick={onRetry}>
        <RefreshCw /> Tentar de novo
      </Button>
    </div>
  )
}
