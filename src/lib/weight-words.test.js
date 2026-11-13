import { describe, it, expect } from "bun:test";
import { weightToArabicWords, integerToArabicWords } from "./weight-words";

describe("invoice weight tafqeet", () => {
  it("writes tons and kilograms in words", () => {
    expect(weightToArabicWords(18222)).toBe("فقط ثمانية عشر طناً و مئتان واثنان وعشرون كيلوغرام لا غير");
  });
  it("writes a single ton", () => {
    expect(weightToArabicWords(1000)).toBe("فقط طن واحد لا غير");
  });
  it("writes two tons", () => {
    expect(weightToArabicWords(2000)).toBe("فقط طِنان لا غير");
  });
  it("writes a few tons", () => {
    expect(weightToArabicWords(5000)).toBe("فقط خمسة أطنان لا غير");
  });
  it("writes kilograms only", () => {
    expect(weightToArabicWords(5)).toBe("فقط خمسة كيلوغرامات لا غير");
    expect(weightToArabicWords(500)).toBe("فقط خمسمئة كيلوغرام لا غير");
    expect(weightToArabicWords(1)).toBe("فقط كيلوغرام واحد لا غير");
    expect(weightToArabicWords(11)).toBe("فقط أحد عشر كيلوغراماً لا غير");
  });
  it("mixes tons and kilograms", () => {
    expect(weightToArabicWords(1500)).toBe("فقط طن واحد و خمسمئة كيلوغرام لا غير");
  });
  it("writes zero", () => {
    expect(weightToArabicWords(0)).toBe("فقط صفر كيلوغرام لا غير");
  });
  it("rounds fractional kilograms", () => {
    expect(weightToArabicWords(18222.4)).toBe(weightToArabicWords(18222));
  });
  it("writes plain numbers", () => {
    expect(integerToArabicWords(0)).toBe("صفر");
    expect(integerToArabicWords(20)).toBe("عشرون");
    expect(integerToArabicWords(125)).toBe("مئة وخمسة وعشرون");
    expect(integerToArabicWords(2000)).toBe("ألفان");
  });
});
