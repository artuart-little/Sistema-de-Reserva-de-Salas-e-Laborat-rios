import { useMemo, useState } from "react"
import { Link, useSearchParams } from "react-router-dom"
import {
  BarChart3,
  CalendarDays,
  CalendarPlus,
  ChevronLeft,
  ChevronRight,
} from "lucide-react"
import { api } from "@/api"
import { cn } from "@/lib/utils"
import { Gantt } from "@/components/Gantt"
import { ItemAgendamento } from "@/components/ItemAgendamento"
import { Badge } from "@/components/ui/badge"
import { Button, buttonVariants } from "@/components/ui/button"
import { Card, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { campoCls } from "@/components/ui/input"
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select"
import { Cabecalho, EstadoCarregando, EstadoErro } from "@/components/Layout"
import {
  TIPO,
  TIPOS_SALA,
  cargoInfo,
  comDatasReserva,
  nomeSala,
  primeiroNome,
} from "@/lib/domain"
import { deYmd, fmtDiaCurto, inicioDoDia, mesmoDia, saudacao, somaDias, ymd } from "@/lib/format"
import { useAgora, useCarregar, useData, useUI } from "@/lib/store"

export default function Agenda() {
  const { salas, ator, loading, error, carregado, refresh, versao } = useData()
  const ui = useUI()
  const agora = useAgora()

  const [params, setParams] = useSearchParams()
  const diaPadrao = useMemo(() => somaDias(inicioDoDia(new Date()), 1), [])
  const diaParam = params.get("dia")
  const dia = /^\d{4}-\d{2}-\d{2}$/.test(diaParam || "") ? deYmd(diaParam) : diaPadrao
  const salaFiltro = params.get("sala") || "TODAS"
  const [mostrarCanceladas, setMostrarCanceladas] = useState(true)

  const dataIso = ymd(dia)

  function atualizarParam(chave, valor) {
    setParams(
      (anterior) => {
        const novo = new URLSearchParams(anterior)
        if (valor == null || valor === "") {
          novo.delete(chave)
        } else {
          novo.set(chave, valor)
        }
        return novo
      },
      { replace: true }
    )
  }

  function setDia(novaData) {
    atualizarParam("dia", ymd(novaData))
  }

  function setSalaFiltro(novaSala) {
    atualizarParam("sala", novaSala === "TODAS" ? null : novaSala)
  }

  // Funcionalidade 1: consulta GET /agenda?data=YYYY-MM-DD[&id_sala=...] -> VIEW v_agenda_dia
  const {
    data: agendaBruta,
    loading: carregandoAgenda,
    error: erroAgenda,
  } = useCarregar(() => api.agendaDia(dataIso, salaFiltro), [dataIso, salaFiltro, versao])

  const reservasDoDia = useMemo(() => comDatasReserva(agendaBruta), [agendaBruta])

  const salasVisiveis = useMemo(() => {
    if (salaFiltro === "TODAS") return salas
    const idAlvo = Number(salaFiltro)
    return salas.filter((s) => s.id_sala === idAlvo)
  }, [salas, salaFiltro])

  const ativasNoDia = reservasDoDia.filter((r) => r.status === "ATIVO").length
  const canceladasNoDia = reservasDoDia.filter((r) => r.status === "CANCELADO").length

  if (!carregado) {
    return loading ? <EstadoCarregando /> : <EstadoErro msg={error} onRetry={refresh} />
  }

  return (
    <>
      <Cabecalho
        titulo={`${saudacao(agora)}, ${primeiroNome(ator)}`}
        acoes={
          <>
            <Link to="/ocupacao" className={buttonVariants({ variant: "outline" })}>
              <BarChart3 /> Ocupação Mensal
            </Link>
            <Button onClick={() => ui.novaReserva({ inicio: dia })}>
              <CalendarPlus /> Nova reserva
            </Button>
          </>
        }
      >
        Agenda diária filtrada diretamente no PostgreSQL via{" "}
        <code className="rounded bg-muted px-1 py-0.5 text-xs text-foreground">v_agenda_dia</code>.
        Clique em uma barra para ver detalhes ou cancelar; clique em um espaço livre para reservar.
      </Cabecalho>

      <div className="grid gap-5 xl:grid-cols-[minmax(0,1fr)_340px]">
        <div className="min-w-0 space-y-5">
          <Card className="min-w-0 overflow-hidden">
            <div className="flex flex-wrap items-center justify-between gap-3 border-b p-4">
              <div>
                <h2 className="font-semibold">Agenda · {fmtDiaCurto(dia)}</h2>
                <p className="mt-0.5 text-xs text-muted-foreground tabular">
                  {carregandoAgenda
                    ? "Consultando v_agenda_dia…"
                    : `${ativasNoDia} ativa(s) · ${canceladasNoDia} cancelada(s)`}
                </p>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <div className="w-52">
                  <Select value={salaFiltro} onValueChange={setSalaFiltro}>
                    <SelectTrigger className="h-8 text-[13px]" aria-label="Filtrar por sala">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent>
                      <SelectItem value="TODAS">Todas as salas ({salas.length})</SelectItem>
                      {salas.map((s) => (
                        <SelectItem key={s.id_sala} value={String(s.id_sala)}>
                          {nomeSala(s)}
                        </SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                </div>
                <SeletorDia dia={dia} setDia={setDia} />
              </div>
            </div>

            {erroAgenda ? (
              <div className="p-6 text-center text-sm text-destructive">{erroAgenda}</div>
            ) : (
              <Gantt
                dia={dia}
                agora={agora}
                reservas={reservasDoDia}
                salas={salasVisiveis}
                mostrarCanceladas={mostrarCanceladas}
                onSelect={ui.abrirReserva}
                onCriar={(prefill) => ui.novaReserva(prefill)}
                onAbrirSala={(id) => ui.abrirSala(id)}
              />
            )}

            <div className="flex flex-wrap items-center gap-x-4 gap-y-2 border-t px-4 py-3 text-xs text-muted-foreground">
              {TIPOS_SALA.map((t) => (
                <span key={t} className="flex items-center gap-1.5">
                  <span className={cn("size-2 rounded-[3px]", TIPO[t].dot)} /> {TIPO[t].label}
                </span>
              ))}
              <label className="ml-auto flex cursor-pointer items-center gap-2">
                <input
                  type="checkbox"
                  checked={mostrarCanceladas}
                  onChange={(e) => setMostrarCanceladas(e.target.checked)}
                  className="size-3.5 accent-[hsl(var(--primary))]"
                />
                Exibir canceladas
              </label>
            </div>
          </Card>

          <Card>
            <CardHeader className="pb-2">
              <CardTitle>Reservas do dia ({reservasDoDia.length})</CardTitle>
              <CardDescription>
                Retorno direto de <code>GET /agenda?data={dataIso}</code>
                {salaFiltro !== "TODAS" ? `&id_sala=${salaFiltro}` : ""} (<code>v_agenda_dia</code>)
              </CardDescription>
            </CardHeader>
            <div className="px-2.5 pb-3">
              {reservasDoDia.length === 0 ? (
                <p className="px-2.5 py-6 text-center text-sm text-muted-foreground">
                  Nenhuma reserva neste filtro de sala/dia.
                </p>
              ) : (
                reservasDoDia.map((r) => (
                  <ItemAgendamento
                    key={r.id_agendamento}
                    reserva={r}
                    agora={agora}
                    onClick={() => ui.abrirReserva(r)}
                  />
                ))
              )}
            </div>
          </Card>
        </div>

        <div className="grid content-start gap-5 md:grid-cols-2 xl:grid-cols-1">
          <SuaAgenda ator={ator} agora={agora} versao={versao} />
        </div>
      </div>
    </>
  )
}

function SeletorDia({ dia, setDia }) {
  const hoje = mesmoDia(dia, new Date())
  const amanha = somaDias(inicioDoDia(new Date()), 1)
  const ehAmanha = mesmoDia(dia, amanha)

  return (
    <div className="flex flex-wrap items-center gap-1">
      <Button
        variant="outline"
        size="icon-sm"
        onClick={() => setDia(somaDias(dia, -1))}
        aria-label="Dia anterior"
      >
        <ChevronLeft />
      </Button>
      <input
        type="date"
        value={ymd(dia)}
        onChange={(e) => {
          if (e.target.value) setDia(deYmd(e.target.value))
        }}
        className={cn(campoCls, "h-8 w-[140px] px-2 text-[13px] tabular")}
        aria-label="Escolher data"
      />
      <Button
        variant="outline"
        size="icon-sm"
        onClick={() => setDia(somaDias(dia, 1))}
        aria-label="Próximo dia"
      >
        <ChevronRight />
      </Button>
      <Button
        variant={hoje ? "subtle" : "outline"}
        size="sm"
        onClick={() => setDia(inicioDoDia(new Date()))}
      >
        Hoje
      </Button>
      <Button
        variant={ehAmanha ? "subtle" : "outline"}
        size="sm"
        onClick={() => setDia(amanha)}
      >
        <CalendarDays className="size-3.5" /> Amanhã
      </Button>
    </div>
  )
}

/** Cartão do usuário ativo — consulta GET /usuarios/{id}/reservas (v_reservas_usuario) */
function SuaAgenda({ ator, agora, versao }) {
  const ui = useUI()
  const { data, loading } = useCarregar(
    () => (ator ? api.reservasUsuario(ator.id) : Promise.resolve([])),
    [ator?.id, versao]
  )

  if (!ator) return null

  const todas = comDatasReserva(data)
  // Comparação pelo horário exato (inicio > agora), alinhada ao banco (NOW())
  const futurasAtivas = todas.filter((r) => r.status === "ATIVO" && r.inicio > agora)
  const recentes = todas.slice(0, 6)
  const infoPerfil = cargoInfo(ator.cargo)

  return (
    <Card>
      <CardHeader className="pb-3">
        <div className="flex items-start justify-between gap-2">
          <div>
            <CardTitle>Sua agenda</CardTitle>
            <CardDescription>
              {ator.nome} · #{ator.id}
            </CardDescription>
          </div>
          <Badge className={infoPerfil.cls}>{infoPerfil.label}</Badge>
        </div>
      </CardHeader>
      <div className="px-5 pb-5">
        <div className="flex items-baseline gap-2">
          <span className="text-4xl font-semibold tracking-tight tabular">
            {loading && !data ? "–" : futurasAtivas.length}
          </span>
          <span className="text-sm text-muted-foreground">reserva(s) futura(s) ativa(s)</span>
        </div>

        <div className="mt-4 -mx-2 space-y-0.5">
          {recentes.length === 0 && !loading && (
            <p className="mx-2 rounded-lg border border-dashed p-3 text-center text-xs text-muted-foreground">
              Nenhuma reserva encontrada para este usuário.
            </p>
          )}
          {recentes.map((r) => (
            <ItemAgendamento
              key={r.id_agendamento}
              reserva={r}
              agora={agora}
              mostrarUsuario={false}
              onClick={() => ui.abrirReserva(r)}
            />
          ))}
        </div>

        <div className="mt-3 grid grid-cols-2 gap-2">
          <Button
            variant="outline"
            size="sm"
            onClick={() => ui.novaReserva({ id_user: ator.id })}
          >
            <CalendarPlus /> Reservar
          </Button>
          <Button variant="outline" size="sm" onClick={() => ui.abrirUsuario(ator.id)}>
            Ver histórico
          </Button>
        </div>
      </div>
    </Card>
  )
}
