import { useMemo, useState } from "react"
import { Calendar, ChevronLeft, ChevronRight, Clock, Layers } from "lucide-react"
import { api } from "@/api"
import { cn } from "@/lib/utils"
import { Aviso } from "@/components/forms/comum"
import { Cabecalho, EstadoCarregando, EstadoErro } from "@/components/Layout"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { Card, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { campoCls } from "@/components/ui/input"
import { tipoInfo } from "@/lib/domain"
import { useCarregar, useData, useUI } from "@/lib/store"

function formatarAnoMes(data) {
  const ano = data.getFullYear()
  const mes = String(data.getMonth() + 1).padStart(2, "0")
  return `${ano}-${mes}`
}

function deslocarMes(anoMes, delta) {
  const [ano, mes] = anoMes.split("-").map(Number)
  const data = new Date(ano, mes - 1 + delta, 1)
  return formatarAnoMes(data)
}

/**
 * Funcionalidade 4: Relatório de ocupação por sala no mês.
 * Consulta exclusivamente `GET /relatorios/ocupacao-mensal?mes=YYYY-MM`
 * apoiado na materialized view `mv_ocupacao_mensal`.
 */
export default function OcupacaoMensal() {
  const { carregado, loading: carregandoBase, error: erroBase, refresh, versao } = useData()
  const ui = useUI()

  // Padrão: mês anterior completo (cheio de histórico do seed) com atalho rápido p/ o mês atual
  const mesAtual = useMemo(() => formatarAnoMes(new Date()), [])
  const mesAnterior = useMemo(() => deslocarMes(mesAtual, -1), [mesAtual])
  const [mes, setMes] = useState(mesAnterior)

  const { data, loading, error } = useCarregar(
    () => api.ocupacaoMensal(mes),
    [mes, versao]
  )

  const linhas = useMemo(() => {
    const lista = Array.isArray(data) ? data : []
    return lista.map((item) => ({
      ...item,
      total_reservas: Number(item.total_reservas) || 0,
      horas_ocupadas: Number(item.horas_ocupadas) || 0,
      taxa_ocupacao_pct: Number(item.taxa_ocupacao_pct) || 0,
    }))
  }, [data])

  const resumo = useMemo(() => {
    let totalReservas = 0
    let totalHoras = 0
    let somaTaxas = 0
    for (const item of linhas) {
      totalReservas += item.total_reservas
      totalHoras += item.horas_ocupadas
      somaTaxas += item.taxa_ocupacao_pct
    }
    const mediaTaxa = linhas.length > 0 ? somaTaxas / linhas.length : 0
    return {
      totalReservas,
      totalHoras,
      mediaTaxa,
      salasZero: linhas.filter((l) => l.taxa_ocupacao_pct === 0).length,
    }
  }, [linhas])

  if (!carregado) {
    return carregandoBase ? <EstadoCarregando /> : <EstadoErro msg={erroBase} onRetry={refresh} />
  }

  return (
    <>
      <Cabecalho
        titulo="Ocupação Mensal"
        acoes={
          <div className="flex flex-wrap items-center gap-1.5">
            <Button
              variant="outline"
              size="icon-sm"
              onClick={() => setMes((m) => deslocarMes(m, -1))}
              aria-label="Mês anterior"
            >
              <ChevronLeft />
            </Button>
            <input
              type="month"
              value={mes}
              onChange={(e) => {
                if (e.target.value) setMes(e.target.value)
              }}
              className={cn(campoCls, "h-8 w-[156px] px-2 text-[13px] tabular")}
              aria-label="Selecionar mês"
            />
            <Button
              variant="outline"
              size="icon-sm"
              onClick={() => setMes((m) => deslocarMes(m, 1))}
              aria-label="Próximo mês"
            >
              <ChevronRight />
            </Button>
            <Button
              variant={mes === mesAnterior ? "subtle" : "outline"}
              size="sm"
              onClick={() => setMes(mesAnterior)}
            >
              Mês anterior ({mesAnterior})
            </Button>
            <Button
              variant={mes === mesAtual ? "subtle" : "outline"}
              size="sm"
              onClick={() => setMes(mesAtual)}
            >
              Mês atual ({mesAtual})
            </Button>
          </div>
        }
      >
        Relatório consolidado por sala no mês de referência <b>{mes}</b>, reutilizando a função{" "}
        <code className="rounded bg-muted px-1 py-0.5 text-xs text-foreground">taxa_ocupacao(sala, mes)</code>{" "}
        (horas reservadas no mês / dias do mês × 14h diárias).
      </Cabecalho>

      {/* Nota discreta exigida sobre o funcionamento da Materialized View */}
      <Aviso className="mb-5">
        Estes números são lidos da materialized view <code>mv_ocupacao_mensal</code> (snapshot analítico pré-calculado).
        Após novas reservas ou cancelamentos, a atualização administrativa é feita no PostgreSQL via{" "}
        <code>REFRESH MATERIALIZED VIEW CONCURRENTLY mv_ocupacao_mensal;</code> — a role restrita{" "}
        <code>app_reservas</code> tem permissão apenas de leitura.
      </Aviso>

      <div className="mb-5 grid gap-3 sm:grid-cols-3">
        <Card className="p-4">
          <div className="flex items-center justify-between text-xs text-muted-foreground">
            <span>Reservas efetivas no mês</span>
            <Calendar className="size-4" />
          </div>
          <p className="mt-2 text-3xl font-semibold tabular">
            {loading && !data ? "–" : resumo.totalReservas.toLocaleString("pt-BR")}
          </p>
        </Card>
        <Card className="p-4">
          <div className="flex items-center justify-between text-xs text-muted-foreground">
            <span>Total de horas ocupadas</span>
            <Clock className="size-4" />
          </div>
          <p className="mt-2 text-3xl font-semibold tabular">
            {loading && !data ? "–" : `${resumo.totalHoras.toFixed(1)} h`}
          </p>
        </Card>
        <Card className="p-4">
          <div className="flex items-center justify-between text-xs text-muted-foreground">
            <span>Taxa média entre {linhas.length} salas</span>
            <Layers className="size-4" />
          </div>
          <p className="mt-2 text-3xl font-semibold tabular">
            {loading && !data ? "–" : `${resumo.mediaTaxa.toFixed(2)}%`}
          </p>
          {resumo.salasZero > 0 && (
            <p className="mt-1 text-xs text-muted-foreground">
              Inclui {resumo.salasZero} sala(s) com 0,00% no mês
            </p>
          )}
        </Card>
      </div>

      <Card className="overflow-hidden">
        <CardHeader className="border-b pb-3">
          <CardTitle>Ocupação por sala · {mes}</CardTitle>
          <CardDescription>
            Ordenado da maior para a menor taxa de ocupação (<code>GET /relatorios/ocupacao-mensal?mes={mes}</code>)
          </CardDescription>
        </CardHeader>

        {error && <p className="p-6 text-center text-sm text-destructive">{error}</p>}

        {!error && loading && !data && (
          <div className="p-6 text-center text-sm text-muted-foreground">
            Carregando relatório de ocupação…
          </div>
        )}

        {!error && !loading && linhas.length === 0 && (
          <div className="p-8 text-center text-sm text-muted-foreground">
            Nenhum dado consolidado em <code>mv_ocupacao_mensal</code> para o mês <b>{mes}</b>.
          </div>
        )}

        {!error && linhas.length > 0 && (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b bg-muted/40 text-xs uppercase tracking-wider text-muted-foreground">
                <tr>
                  <th className="px-4 py-3">Sala</th>
                  <th className="px-4 py-3">Bloco</th>
                  <th className="px-4 py-3">Tipo</th>
                  <th className="px-4 py-3 text-right">Reservas</th>
                  <th className="px-4 py-3 text-right">Horas</th>
                  <th className="w-56 px-4 py-3">Taxa de ocupação</th>
                </tr>
              </thead>
              <tbody className="divide-y">
                {linhas.map((item) => {
                  const info = tipoInfo(item.tipo)
                  const larguraBarra = Math.max(0, Math.min(100, item.taxa_ocupacao_pct))
                  return (
                    <tr
                      key={`${item.sala_id}-${item.mes}`}
                      className="transition-colors hover:bg-muted/40"
                    >
                      <td className="px-4 py-3">
                        <button
                          type="button"
                          onClick={() => ui.abrirSala(item.sala_id)}
                          className="text-left hover:underline"
                        >
                          <span className="block font-medium">{item.sala_codigo}</span>
                          <span className="block text-xs text-muted-foreground">
                            {item.sala_nome}
                          </span>
                        </button>
                      </td>
                      <td className="px-4 py-3 text-muted-foreground">{item.bloco}</td>
                      <td className="px-4 py-3">
                        <Badge className={info.soft}>{info.label}</Badge>
                      </td>
                      <td className="px-4 py-3 text-right font-medium tabular">
                        {item.total_reservas}
                      </td>
                      <td className="px-4 py-3 text-right tabular">
                        {item.horas_ocupadas.toFixed(2)} h
                      </td>
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-2.5">
                          <div className="h-2 flex-1 overflow-hidden rounded-full bg-muted">
                            <div
                              className={cn("h-full rounded-full transition-all", info.line)}
                              style={{ width: `${larguraBarra}%` }}
                            />
                          </div>
                          <span className="w-14 text-right text-xs font-semibold tabular">
                            {item.taxa_ocupacao_pct.toFixed(2)}%
                          </span>
                        </div>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </>
  )
}
