import { Navigate, Route, Routes } from "react-router-dom"
import { FormAgendamento } from "@/components/forms/FormAgendamento"
import { MobileNav, Sidebar, Topbar } from "@/components/Layout"
import { Paineis } from "@/components/paineis/Paineis"
import { Dialog } from "@/components/ui/overlay"
import { Toaster } from "@/components/ui/toaster"
import { useUI } from "@/lib/store"
import Agenda from "@/pages/Agenda"
import OcupacaoMensal from "@/pages/OcupacaoMensal"

function ModalNovaReserva() {
  const ui = useUI()
  const aberto = ui.modal?.tipo === "reserva"

  return (
    <Dialog
      open={aberto}
      onClose={ui.fecharModal}
      title="Nova reserva"
      description="Os dados são enviados diretamente à função create_agendamento(...) no PostgreSQL."
    >
      {aberto && (
        <FormAgendamento prefill={ui.modal.prefill} onDone={ui.fecharModal} />
      )}
    </Dialog>
  )
}

export default function App() {
  return (
    <div className="min-h-screen">
      <Sidebar />
      <div className="md:pl-[88px]">
        <Topbar />
        <main className="mx-auto max-w-[1680px] px-4 pb-28 md:px-8 md:pb-12">
          <Routes>
            <Route path="/" element={<Agenda />} />
            <Route path="/ocupacao" element={<OcupacaoMensal />} />
            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </main>
      </div>
      <MobileNav />
      <Paineis />
      <ModalNovaReserva />
      <Toaster />
    </div>
  )
}
