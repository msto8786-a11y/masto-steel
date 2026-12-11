import { describe, it, expect } from "bun:test";
import { validateCustomerFlatten } from "./customer-coils";
describe("customer coil service", () => {
  it("balances 1000 kg into 990 kg sheets and 10 kg customer scrap", () => {
    expect(validateCustomerFlatten(1000,[{length:600,weight:990,count:50}],10)).toBeNull();
    expect(validateCustomerFlatten(1000,[{length:600,weight:990,count:50}],0)).not.toBeNull();
  });
  it("accepts an unknown count of zero but not fractional or negative counts", () => {
    expect(validateCustomerFlatten(1000,[{length:600,weight:1000,count:0}],0)).toBeNull();
    for(const count of [-1,1.5]) expect(validateCustomerFlatten(1000,[{length:600,weight:1000,count}],0)).not.toBeNull();
  });
});
import { customerOwners as owners2 } from "./customer-coils";
import { test as t2, expect as e2 } from "bun:test";
t2("owner picker lists each saved owner once", () => {
  e2(owners2([{ owner_name: "أحمد" }, { owner_name: " أحمد " }, { owner_name: "سامر" }])).toEqual(["أحمد", "سامر"]);
});
