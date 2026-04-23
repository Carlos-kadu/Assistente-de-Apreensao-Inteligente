import re
import time
from typing import Any

from PIL import Image, ImageOps, ImageStat


class EvidenceImageAnalysisService:
    def analyze(self, image_file) -> dict[str, Any]:
        start = time.perf_counter()

        image = Image.open(image_file).convert("RGB")
        preprocessed = self._preprocess(image)
        ocr_text, ocr_engine = self._extract_text(preprocessed)

        extracted = self._extract_fields(ocr_text)
        category, category_confidence = self._suggest_category(ocr_text, extracted)
        condition, condition_confidence = self._suggest_condition(preprocessed, ocr_text)
        checklist = self._build_checklist(category)

        elapsed_ms = int((time.perf_counter() - start) * 1000)

        return {
            "ocr": {
                "engine": ocr_engine,
                "text": ocr_text,
            },
            "extracted_fields": extracted,
            "suggestions": {
                "category": category,
                "category_confidence": category_confidence,
                "condition": condition,
                "condition_confidence": condition_confidence,
                "checklist": checklist,
            },
            "latency_ms": elapsed_ms,
        }

    def _preprocess(self, image: Image.Image) -> Image.Image:
        gray = ImageOps.grayscale(image)
        return ImageOps.autocontrast(gray)

    def _extract_text(self, image: Image.Image) -> tuple[str, str]:
        try:
            import pytesseract
        except ImportError:
            return "", "unavailable"

        try:
            text = pytesseract.image_to_string(image, lang="por+eng")
            return text or "", "pytesseract"
        except Exception:
            return "", "pytesseract_error"

    def _extract_fields(self, ocr_text: str) -> dict[str, str]:
        normalized = ocr_text.upper()
        return {
            "imei": self._extract_imei(normalized),
            "license_plate": self._extract_license_plate(normalized),
            "serial_number": self._extract_serial_number(normalized),
        }

    def _extract_imei(self, text: str) -> str:
        candidates = re.findall(r"(?:\D|^)(\d{15})(?:\D|$)", text)
        return candidates[0] if candidates else ""

    def _extract_license_plate(self, text: str) -> str:
        # Legacy and Mercosul formats.
        pattern = r"\b([A-Z]{3}[0-9][A-Z0-9][0-9]{2}|[A-Z]{3}-?[0-9]{4})\b"
        match = re.search(pattern, text)
        return match.group(1).replace("-", "") if match else ""

    def _extract_serial_number(self, text: str) -> str:
        keyword_pattern = r"(?:S/N|SN|SERIAL|NUMERO DE SERIE|N SERIE)\s*[:\-]?\s*([A-Z0-9\-]{5,})"
        match = re.search(keyword_pattern, text)
        if match:
            return match.group(1)

        generic_candidates = re.findall(r"\b[A-Z0-9\-]{8,}\b", text)
        return generic_candidates[0] if generic_candidates else ""

    def _suggest_category(self, ocr_text: str, extracted: dict[str, str]) -> tuple[str, float]:
        text = ocr_text.upper()

        if extracted.get("imei"):
            return "PHONE", 0.92
        if extracted.get("license_plate"):
            return "VEHICLE", 0.92

        firearm_keywords = ["REVOLVER", "PISTOLA", "CARABINA", "CALIBRE", "TAURUS", "GLOCK"]
        narcotic_keywords = ["COCAINA", "MACONHA", "CRACK", "ENTORPECENTE"]
        document_keywords = ["RG", "CPF", "CARTEIRA", "DOCUMENTO", "PASSAPORTE"]

        if any(word in text for word in firearm_keywords):
            return "FIREARM", 0.8
        if any(word in text for word in narcotic_keywords):
            return "NARCOTIC", 0.75
        if any(word in text for word in document_keywords):
            return "DOCUMENT", 0.75

        return "OTHER", 0.5

    def _suggest_condition(self, image: Image.Image, ocr_text: str) -> tuple[str, float]:
        text = ocr_text.upper()
        if any(word in text for word in ["AVARIADO", "DANIFICADO", "QUEBRADO", "TRINCADO", "OXIDADO"]):
            return "DAMAGED", 0.85

        stats = ImageStat.Stat(image)
        brightness_mean = stats.mean[0] if stats.mean else 0
        contrast_stddev = stats.stddev[0] if stats.stddev else 0

        if brightness_mean >= 150 and contrast_stddev >= 55:
            return "NEW", 0.65
        if contrast_stddev <= 22:
            return "DAMAGED", 0.6

        return "USED", 0.7

    def _build_checklist(self, category: str) -> list[str]:
        by_category = {
            "PHONE": [
                "Conferir IMEI no aparelho e na embalagem",
                "Verificar estado da tela e carcaca",
                "Registrar acessorios (chip, capa, carregador)",
            ],
            "FIREARM": [
                "Conferir numero de serie no corpo da arma",
                "Verificar calibre e fabricante",
                "Registrar estado do cano e gatilho",
            ],
            "VEHICLE": [
                "Conferir placa e chassi",
                "Verificar sinais visiveis de adulteracao",
                "Registrar avarias externas relevantes",
            ],
            "DOCUMENT": [
                "Conferir legibilidade dos dados principais",
                "Registrar numero e orgao emissor",
                "Verificar rasuras aparentes",
            ],
            "NARCOTIC": [
                "Registrar tipo aparente da substancia",
                "Conferir acondicionamento da evidencia",
                "Anotar quantidade e fracionamento",
            ],
            "OTHER": [
                "Descrever marca e modelo",
                "Registrar numero identificador, se houver",
                "Anotar estado geral do item",
            ],
        }
        return by_category.get(category, by_category["OTHER"])
