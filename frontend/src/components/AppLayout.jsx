export default function AppLayout({ children }) {
  return (
    <div className="flex min-h-screen flex-col bg-[#fafafa] font-sans text-neutral-950">
      <header className="sticky top-0 z-10 border-b border-neutral-200 bg-white/80 backdrop-blur-sm">
        <div className="mx-auto flex max-w-xl items-center justify-between px-5 py-3">
          <span className="text-[13px] font-semibold tracking-tight">
            Payment Portal - CDE
          </span>
          <span className="text-[11px] font-medium text-neutral-500">
            Zero-Trust CDE
          </span>
        </div>
      </header>

      <main className="flex flex-1 items-start justify-center px-5 py-16 sm:items-center sm:py-0">
        <div className="w-full max-w-[440px] rounded-xl border border-neutral-200 bg-white p-6 sm:p-8">
          {children}
        </div>
      </main>
    </div>
  );
}
