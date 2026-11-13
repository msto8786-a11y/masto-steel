import { createFileRoute } from "@tanstack/react-router";
import { AppShell } from "@/components/AppShell";
import { CustomerCoils } from "@/components/CustomerCoils";
export const Route=createFileRoute("/_authenticated/customer-coils")({
  head:()=>({meta:[{title:"أمانات التفريد | ماستو ستيل"},{name:"description",content:"استلام وتفريد وتسليم رولات العملاء خارج مخزون الشركة."},{property:"og:title",content:"أمانات التفريد | ماستو ستيل"},{property:"og:description",content:"خدمة تفريد أمانات العملاء مع نسخة مستقلة للمحاسبة."},{property:"og:type",content:"website"},{name:"twitter:card",content:"summary_large_image"}]}),
  component:()=> <AppShell title="أمانات التفريد" backTo="/services"><CustomerCoils/></AppShell>,
});