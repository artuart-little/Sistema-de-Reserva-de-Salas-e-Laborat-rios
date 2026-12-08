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
import {
  PERFIS_USUARIO,
  TIPO,
  TIPOS_SALA,
  nomeSala,
  perfilInfo,
} from "@/lib/domain"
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
for (let m = 7 * 60; m <= 23 * 60 + 30; m += 30) {
  HORARIOS.push(`${pad(Math.floor(m / 60))}:${pad(m % 60)}`)
}

/** Seletor de usuário alimentado exclusivamente por `v_usuarios` */
function SeletorUsuario({ usuarios, value, onChange }) {
  const [perfil, setPerfil] = useState(TODOS)
  const [busca, setBusca] = useState("")

  const q = normalizarTexto(busca.trim())
  const filtrados = usuarios.filter((u) => {
    const batePerfil = perfil === TODOS || u.perfil === perfil
    const bateBusca = normalizarTexto(`${u.nome} ${u.matricula}`).includes(q)
    return batePerfil && bateBusca
  })

  return (
    <div className="grid gap-2">
      <div className="grid grid-cols-[1fr_1.4fr] gap-2">
        <Select value={perfil} onValueChange={setPerfil}>
          <SelectTrigger aria-label="Filtrar por perfil">
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value={TODOS}>Todos os perfis</SelectItem>
            {PERFIS_USUARIO.map((p) => (
              <SelectItem key={p} value={p}>
                {perfilInfo(p).label}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
        <div className="relative">
          <Search className="pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
          <Input
            value={busca}
            onChange={(e) => setBusca(e.target.value)}
            placeholder="Buscar nome ou matrícula…"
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
              {perfilInfo(u.perfil).label} · #{u.id}
            </span>
          </button>
        ))}
      </div>
    </div>
  )
}

/**
 * Formulário de criação de reserva -> chama `POST /reservas` (`criar_reserva(...)`).
 *
 * Regras importantes:
 *   - Nenhuma validação de regra de negócio é executada em JavaScript (capacidade,
 *     duração, horário já passado, conflito de horário ou qtd <= 0).
 *   - Os timestamps `inicio` e `fim` são montados com offset explícito `-03:00`
 *     (`YYYY-MM-DDTHH:MM:00-03:00`), nunca usando `.toISOString()` em UTC.
 */
export function FormAgendamento({ prefill = {}, onDone }) {
  const { salas, usuarios, ator, notificarAlteracao } = useData()
  const ui = useUI()

  const dataBase = prefill.inicio
    ? new Date(prefill.inicio)
    : somaDias(inicioDoDia(new Date()), 1)
  const horaInicial = prefill.inicio ? fmtHora(dataBase) : "08:00"
  const [hIni, mIni] = horaInicial.split(":").map(Number)
  const fimMinutos = Math.min(hIni * 60 + mIni + 120, 23 * 60)
  const horaFinalPadrao = `${pad(Math.floor(fimMinutos / 60))}:${pad(fimMinutos % 60)}`

  const [formulario, setFormulario] = useState({
    usuario_id: String(prefill.usuario_id ?? ator?.id ?? ""),
    sala_id: String(prefill.sala_id ?? (salas[0]?.id || "")),
    data: ymd(dataBase),
    hora_inicio: HORARIOS.includes(horaInicial) ? horaInicial : "08:00",
    hora_fim: HORARIOS.includes(horaFinalPadrao) ? horaFinalPadrao : "10:00",
    qtd_participantes: "20",
    finalidade: "",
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
    if (!formulario.sala_id || !formulario.usuario_id) {
      ui.toast("Selecione a sala e o usuário antes de enviar.", "erro")
      return
    }

    // Offset explícito -03:00 (America/Sao_Paulo), evitando conversão em UTC (.toISOString).
    const inicioComOffset = `${formulario.data}T${formulario.hora_inicio}:00-03:00`
    const fimComOffset = `${formulario.data}T${formulario.hora_fim}:00-03:00`

    const qtdNumerica =
      formulario.qtd_participantes.trim() === "" ? 0 : parseInt(formulario.qtd_participantes, 10)

    setEnviando(true)
    try {
      const criada = await api.criarReserva({
        sala_id: Number(formulario.sala_id),
        usuario_id: Number(formulario.usuario_id),
        inicio: inicioComOffset,
        fim: fimComOffset,
        qtd_participantes: Number.isNaN(qtdNumerica) ? 0 : qtdNumerica,
        finalidade: formulario.finalidade,
      })

      const salaEscolhida = salas.find((s) => String(s.id) === formulario.sala_id)
      const usuarioEscolhido = usuarios.find((u) => String(u.id) === formulario.usuario_id)
      ui.toast(
        `Reserva #${criada.reserva_id} criada${salaEscolhida ? ` em ${salaEscolhida.codigo}` : ""}${usuarioEscolhido ? ` para ${usuarioEscolhido.nome}` : ""}.`
      )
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
            value={formulario.usuario_id}
            onChange={atualizarCampo("usuario_id")}
          />
        </Field>

        <Field label="Sala">
          <Select value={formulario.sala_id} onValueChange={atualizarCampo("sala_id")}>
            <SelectTrigger>
              <SelectValue placeholder="Selecione uma sala…" />
            </SelectTrigger>
            <SelectContent>
              {TIPOS_SALA.map((tipo) => {
                const salasDoTipo = salas.filter((s) => s.tipo === tipo)
                if (salasDoTipo.length === 0) return null
                return (
                  <SelectGroup key={tipo}>
                    <SelectLabel>{TIPO[tipo].plural}</SelectLabel>
                    {salasDoTipo.map((s) => (
                      <SelectItem key={s.id} value={String(s.id)}>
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
          <Field label="Término (-03:00)">
            <Select value={formulario.hora_fim} onValueChange={atualizarCampo("hora_fim")}>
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
        </div>

        <div className="grid gap-3 sm:grid-cols-[150px_1fr]">
          <Field label="Participantes">
            {/* Input simples sem travas min/max: capacidade e qtd <= 0 são validadas pelo PostgreSQL */}
            <Input
              type="number"
              value={formulario.qtd_participantes}
              onChange={(e) => atualizarCampo("qtd_participantes")(e.target.value)}
              className="tabular"
            />
          </Field>
          <Field label="Finalidade">
            <Input
              type="text"
              value={formulario.finalidade}
              onChange={(e) => atualizarCampo("finalidade")(e.target.value)}
              placeholder="Ex.: Aula prática de Banco de Dados"
            />
          </Field>
        </div>

        <Aviso>
          Todas as regras (conflito de horário, bloqueio de horário passado, capacidade da sala e duração de 30m a 4h) são validadas exclusivamente no PostgreSQL.
        </Aviso>
      </div>

      <Rodape funcao="criar_reserva()">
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
