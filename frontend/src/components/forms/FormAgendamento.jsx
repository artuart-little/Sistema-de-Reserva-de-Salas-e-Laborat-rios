import { useState } from "react"
import { Search } from "lucide-react"
import { api } from "@/api"
import { cn } from "@/lib/utils"
import { Button } from "@/components/ui/button"
import { Field } from "@/components/ui/fields"
import { Input } from "@/components/ui/input"
import {
  Select,
  SelectContent,
  SelectGroup,
  SelectItem,
  SelectLabel,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select"
import { CARGOS, TIPO, TIPOS_SALA, cargoInfo, nomeSala } from "@/lib/domain"
import { fmtHora, inicioDoDia, somaDias, ymd } from "@/lib/format"
import { useData, useUI } from "@/lib/store"
import { Aviso, Rodape } from "./comum"

const TODOS = "__todos__"

function normalizarTexto(texto) {
  return String(texto ?? "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
}

const pad = (n) => String(n).padStart(2, "0")
const HORARIOS = []
for (let m = 8 * 60; m <= 18 * 60; m += 30) {
  HORARIOS.push(`${pad(Math.floor(m / 60))}:${pad(m % 60)}`)
}

/** Seletor de usuário alimentado pela function `view_all_user()` */
function SeletorUsuario({ usuarios, value, onChange }) {
  const [perfil, setPerfil] = useState(TODOS)
  const [busca, setBusca] = useState("")

  const q = normalizarTexto(busca.trim())
  const filtrados = usuarios.filter((u) => {
    const batePerfil = perfil === TODOS || u.cargo === perfil
    const bateBusca = normalizarTexto(u.nome).includes(q)
    return batePerfil && bateBusca
  })

  return (
    <div className="grid gap-2">
      <div className="grid grid-cols-[1fr_1.4fr] gap-2">
        <Select value={perfil} onValueChange={setPerfil}>
          <SelectTrigger aria-label="Filtrar por cargo">
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value={TODOS}>Todos os cargos</SelectItem>
            {CARGOS.map((p) => (
              <SelectItem key={p} value={p}>
                {cargoInfo(p).label}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
        <div className="relative">
          <Search className="pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
          <Input
            value={busca}
            onChange={(e) => setBusca(e.target.value)}
            placeholder="Buscar nome…"
            className="pl-9"
            autoComplete="off"
          />
        </div>
      </div>
      <div className="scrollbar-thin max-h-36 overflow-y-auto rounded-lg border bg-background/40 p-1">
        {filtrados.length === 0 && (
          <p className="px-2.5 py-3 text-center text-xs text-muted-foreground">
            Nenhum usuário encontrado.
          </p>
        )}
        {filtrados.map((u) => (
          <button
            key={u.id}
            type="button"
            onClick={() => onChange(String(u.id))}
            className={cn(
              "flex w-full items-center gap-2 rounded-md px-2.5 py-1.5 text-left text-sm hover:bg-muted",
              String(u.id) === value && "bg-primary/15 font-semibold"
            )}
          >
            <span className="flex-1 truncate">{u.nome}</span>
            <span className="text-xs text-muted-foreground">
              {cargoInfo(u.cargo).label} · #{u.id}
            </span>
          </button>
        ))}
      </div>
    </div>
  )
}

/**
 * Formulário de criação de reserva -> chama `POST /agendamentos` (`create_agendamento(...)`).
 *
 * Regras importantes:
 *   - Nenhuma validação de regra de negócio é executada em JavaScript (turno,
 *     horário já passado, limite de 3 reservas, conflito de horário).
 *   - `data_in` é montado com offset explícito `-03:00`
 *     (`YYYY-MM-DDTHH:MM:00-03:00`), nunca usando `.toISOString()` em UTC.
 *   - `periodo`: 1 = 2 horas, 2 = 4 horas (o banco calcula `data_out`).
 */
export function FormAgendamento({ prefill = {}, onDone }) {
  const { salas, usuarios, ator, notificarAlteracao } = useData()
  const ui = useUI()

  const dataBase = prefill.inicio
    ? new Date(prefill.inicio)
    : somaDias(inicioDoDia(new Date()), 1)
  const horaInicial = prefill.inicio ? fmtHora(dataBase) : "08:00"

  const [formulario, setFormulario] = useState({
    id_user: String(prefill.id_user ?? ator?.id ?? ""),
    id_sala: String(prefill.id_sala ?? (salas[0]?.id_sala || "")),
    data: ymd(dataBase),
    hora_inicio: HORARIOS.includes(horaInicial) ? horaInicial : "08:00",
    periodo: "1",
  })
  const [enviando, setEnviando] = useState(false)

  function atualizarCampo(campo) {
    return (valor) => {
      setFormulario((anterior) => ({ ...anterior, [campo]: valor }))
    }
  }

  async function enviar(e) {
    e.preventDefault()

    // Checa apenas se sala e usuário foram selecionados para montar o JSON com inteiros.
    if (!formulario.id_sala || !formulario.id_user) {
      ui.toast("Selecione a sala e o usuário antes de enviar.", "erro")
      return
    }

    // Offset explícito -03:00 (America/Sao_Paulo), evitando conversão em UTC (.toISOString).
    const inicioComOffset = `${formulario.data}T${formulario.hora_inicio}:00-03:00`

    setEnviando(true)
    try {
      const criada = await api.criarReserva({
        id_sala: Number(formulario.id_sala),
        id_user: Number(formulario.id_user),
        data_in: inicioComOffset,
        periodo: Number(formulario.periodo),
      })

      ui.toast(`Reserva #${criada.id_agendamento} criada em ${nomeSala(criada)} para ${criada.usuario}.`)
      notificarAlteracao()
      if (onDone) {
        onDone()
      }
    } catch (erro) {
      // Exibe diretamente a mensagem de erro devolvida pelo PostgreSQL (400 ou 409)
      ui.toast(erro.message, "erro")
    } finally {
      setEnviando(false)
    }
  }

  return (
    <form onSubmit={enviar} noValidate>
      <div className="grid gap-4 p-5">
        <Field label="Usuário solicitante">
          <SeletorUsuario
            usuarios={usuarios}
            value={formulario.id_user}
            onChange={atualizarCampo("id_user")}
          />
        </Field>

        <Field label="Sala">
          <Select value={formulario.id_sala} onValueChange={atualizarCampo("id_sala")}>
            <SelectTrigger>
              <SelectValue placeholder="Selecione uma sala…" />
            </SelectTrigger>
            <SelectContent>
              {TIPOS_SALA.map((tipo) => {
                const salasDoTipo = salas.filter((s) => s.tipo_sala === tipo)
                if (salasDoTipo.length === 0) return null
                return (
                  <SelectGroup key={tipo}>
                    <SelectLabel>{TIPO[tipo].plural}</SelectLabel>
                    {salasDoTipo.map((s) => (
                      <SelectItem key={s.id_sala} value={String(s.id_sala)}>
                        {nomeSala(s)} ({s.capacidade} lug.)
                      </SelectItem>
                    ))}
                  </SelectGroup>
                )
              })}
            </SelectContent>
          </Select>
        </Field>

        <div className="grid gap-3 sm:grid-cols-3">
          <Field label="Data">
            <Input
              type="date"
              value={formulario.data}
              onChange={(e) => atualizarCampo("data")(e.target.value)}
            />
          </Field>
          <Field label="Início (-03:00)">
            <Select
              value={formulario.hora_inicio}
              onValueChange={atualizarCampo("hora_inicio")}
            >
              <SelectTrigger className="tabular">
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                {HORARIOS.map((h) => (
                  <SelectItem key={h} value={h} className="tabular">
                    {h}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </Field>
          <Field label="Duração">
            <Select value={formulario.periodo} onValueChange={atualizarCampo("periodo")}>
              <SelectTrigger>
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                <SelectItem value="1">2 horas</SelectItem>
                <SelectItem value="2">4 horas</SelectItem>
              </SelectContent>
            </Select>
          </Field>
        </div>

        <Aviso>
          Todas as regras (turnos 08:00–12:10 e 14:00–18:10, horário passado, limite de 3 reservas futuras e conflito de horário) são validadas exclusivamente no PostgreSQL.
        </Aviso>
      </div>

      <Rodape funcao="create_agendamento()">
        <Button variant="ghost" onClick={onDone}>
          Fechar
        </Button>
        <Button type="submit" disabled={enviando}>
          {enviando ? "Reservando…" : "Confirmar reserva"}
        </Button>
      </Rodape>
    </form>
  )
}
