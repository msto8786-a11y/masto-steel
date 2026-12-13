import { createContext, useContext, useEffect, useState, type ReactNode } from "react";
import { Moon, Sun } from "lucide-react";
import { Button } from "@/components/ui/button";

const ThemeContext = createContext({ light: false, toggle: () => {} });

export function ThemeProvider({ children }: { children: ReactNode }) {
  const [light, setLight] = useState(false);

  useEffect(() => {
    document.documentElement.classList.toggle("light", light);
    document.documentElement.classList.toggle("dark", !light);
    document.querySelector('meta[name="theme-color"]')?.setAttribute("content", light ? "#f5f6f8" : "#141414");
  }, [light]);

  return (
    <ThemeContext.Provider value={{ light, toggle: () => setLight((value) => !value) }}>
      {children}
    </ThemeContext.Provider>
  );
}

export function ThemeToggle() {
  const { light, toggle } = useContext(ThemeContext);
  const label = light ? "تفعيل الوضع الداكن" : "تفعيل الوضع الفاتح";
  return (
    <Button type="button" variant="outline" size="icon" className="size-10 shrink-0 no-print" onClick={toggle} aria-label={label} title={label}>
      {light ? <Moon className="size-5" /> : <Sun className="size-5" />}
    </Button>
  );
}