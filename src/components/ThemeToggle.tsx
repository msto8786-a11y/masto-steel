import { createContext, useContext, useEffect, useState, type ReactNode } from "react";
import { Moon, Sun } from "lucide-react";
import { Button } from "@/components/ui/button";

export const THEME_KEY = "masto:theme";
/** Runs before hydration so the saved appearance never flashes back to dark. */
export const THEME_BOOT_SCRIPT = `try{var l=localStorage.getItem("${THEME_KEY}")==="light";var c=document.documentElement.classList;c.toggle("light",l);c.toggle("dark",!l)}catch(e){}`;

const ThemeContext = createContext({ light: false, toggle: () => {} });

export function ThemeProvider({ children }: { children: ReactNode }) {
  const [light, setLight] = useState(false);
  const [ready, setReady] = useState(false);

  useEffect(() => {
    setLight(localStorage.getItem(THEME_KEY) === "light");
    setReady(true);
  }, []);

  useEffect(() => {
    if (!ready) return;
    localStorage.setItem(THEME_KEY, light ? "light" : "dark");
    document.documentElement.classList.toggle("light", light);
    document.documentElement.classList.toggle("dark", !light);
    document.querySelector('meta[name="theme-color"]')?.setAttribute("content", light ? "#f5f6f8" : "#141414");
  }, [light, ready]);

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