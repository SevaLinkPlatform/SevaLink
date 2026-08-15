import { createContext, useCallback, useContext, useState } from 'react';
import { CheckCircle2, AlertCircle, Info, X } from 'lucide-react';

const ToastContext = createContext(null);

export function ToastProvider({ children }) {
  const [toasts, setToasts] = useState([]);

  const dismiss = useCallback((id) => {
    setToasts((prev) => prev.filter((t) => t.id !== id));
  }, []);

  const push = useCallback(
    (message, type = 'info') => {
      const id = `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`;
      setToasts((prev) => [...prev.slice(-3), { id, message, type }]);
      setTimeout(() => dismiss(id), 3800);
    },
    [dismiss]
  );

  const api = {
    success: (msg) => push(msg, 'success'),
    error: (msg) => push(msg, 'error'),
    info: (msg) => push(msg, 'info'),
  };

  return (
    <ToastContext.Provider value={api}>
      {children}
      <div
        aria-live="polite"
        className="fixed bottom-4 inset-x-4 sm:inset-x-auto sm:bottom-5 sm:right-5 z-[100] flex flex-col gap-2 sm:w-full max-w-sm pointer-events-none"
      >
        {toasts.map((toast) => {
          const Icon =
            toast.type === 'success'
              ? CheckCircle2
              : toast.type === 'error'
              ? AlertCircle
              : Info;
          const tone =
            toast.type === 'success'
              ? 'border-status-positive/25 text-status-positive'
              : toast.type === 'error'
              ? 'border-status-danger/25 text-status-danger'
              : 'border-stone-hairline text-ink-secondary';

          return (
            <div
              key={toast.id}
              className={`pointer-events-auto animate-seva-modal flex items-start gap-3 rounded-[12px] bg-stone-surface border ${tone} px-4 py-3 shadow-[0_8px_24px_rgba(0,0,0,0.08)]`}
            >
              <Icon className="w-4 h-4 mt-0.5 shrink-0" strokeWidth={1.75} />
              <p className="text-[13px] leading-5 text-ink-primary flex-1 min-w-0 break-words">
                {toast.message}
              </p>
              <button
                type="button"
                onClick={() => dismiss(toast.id)}
                className="text-ink-muted hover:text-ink-primary transition-colors duration-150 p-0.5 rounded-[6px]"
                aria-label="Dismiss notification"
              >
                <X className="w-3.5 h-3.5" strokeWidth={1.75} />
              </button>
            </div>
          );
        })}
      </div>
    </ToastContext.Provider>
  );
}

// eslint-disable-next-line react-refresh/only-export-components
export function useToast() {
  const ctx = useContext(ToastContext);
  if (!ctx) {
    return {
      success: () => {},
      error: () => {},
      info: () => {},
    };
  }
  return ctx;
}
