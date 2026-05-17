import logging
from io import BytesIO
from pathlib import Path

from django.core.files.base import ContentFile
from PIL import Image

logger = logging.getLogger(__name__)

try:
    import cv2
    import numpy as np
except Exception:  # pragma: no cover - fallback em ambiente sem opencv
    cv2 = None
    np = None

try:
    import mediapipe as mp
except Exception:  # pragma: no cover - fallback em ambiente sem mediapipe
    mp = None


class FacePrivacyService:
    def __init__(self) -> None:
        self.enabled = cv2 is not None and np is not None
        self.mp_enabled = self.enabled and mp is not None
        self.mp_face_detection_module = None
        self.face_cascade = None
        self.eye_cascade = None
        self.mp_face_short = None
        self.mp_face_long = None
        if self.enabled:
            cascade_path = f"{cv2.data.haarcascades}haarcascade_frontalface_default.xml"
            self.face_cascade = cv2.CascadeClassifier(cascade_path)
            eye_cascade_path = f"{cv2.data.haarcascades}haarcascade_eye.xml"
            self.eye_cascade = cv2.CascadeClassifier(eye_cascade_path)
            if self.mp_enabled:
                self.mp_face_detection_module = self._resolve_mediapipe_face_detection_module()
                if self.mp_face_detection_module is not None:
                    self.mp_face_short = self.mp_face_detection_module.FaceDetection(
                        model_selection=0,
                        min_detection_confidence=0.45,
                    )
                    self.mp_face_long = self.mp_face_detection_module.FaceDetection(
                        model_selection=1,
                        min_detection_confidence=0.40,
                    )
                else:
                    self.mp_enabled = False
                    logger.warning("Mediapipe instalado sem modulo de face detection. Usando fallback OpenCV.")
        else:
            logger.warning("OpenCV/Numpy indisponiveis. Desfoque de rostos desativado.")

    def _resolve_mediapipe_face_detection_module(self):
        """
        Compatibilidade entre layouts diferentes do pacote mediapipe.
        """
        try:
            solutions = getattr(mp, "solutions", None)
            if solutions and hasattr(solutions, "face_detection"):
                return solutions.face_detection
        except Exception:
            logger.debug("Falha ao resolver mediapipe.solutions", exc_info=True)

        try:
            from mediapipe.python.solutions import face_detection

            return face_detection
        except Exception:
            logger.debug("Falha ao resolver mediapipe.python.solutions.face_detection", exc_info=True)
            return None

    def _rotate_image(self, image, angle):
        if angle == 90:
            return cv2.rotate(image, cv2.ROTATE_90_CLOCKWISE)
        if angle == 180:
            return cv2.rotate(image, cv2.ROTATE_180)
        if angle == 270:
            return cv2.rotate(image, cv2.ROTATE_90_COUNTERCLOCKWISE)
        return image

    def _map_box_to_original(self, x, y, w, h, angle, orig_width, orig_height):
        if angle == 0:
            return x, y, w, h
        if angle == 90:
            # Rotated image shape is (orig_width, orig_height)
            return orig_width - (y + h), x, h, w
        if angle == 180:
            return orig_width - (x + w), orig_height - (y + h), w, h
        if angle == 270:
            return y, orig_height - (x + w), h, w
        return x, y, w, h

    def _has_eyes(self, gray_roi):
        if self.eye_cascade is None:
            return True
        eyes = self.eye_cascade.detectMultiScale(
            gray_roi,
            scaleFactor=1.1,
            minNeighbors=4,
            minSize=(8, 8),
        )
        return len(eyes) >= 1

    def _detect_faces(self, bgr_array):
        mp_boxes = self._detect_faces_mediapipe(bgr_array)
        if mp_boxes:
            return self._merge_overlapping_boxes(mp_boxes)

        # Fallback legacy detector when mediapipe is not available or returned no face.
        return self._detect_faces_haar(bgr_array)

    def _detect_faces_mediapipe(self, bgr_array):
        if not self.mp_enabled or self.mp_face_short is None or self.mp_face_long is None:
            return []

        height, width = bgr_array.shape[:2]
        all_boxes = []
        for angle in (0, 90, 180, 270):
            rotated = self._rotate_image(bgr_array, angle)
            rgb = cv2.cvtColor(rotated, cv2.COLOR_BGR2RGB)
            detections = []
            short_result = self.mp_face_short.process(rgb)
            long_result = self.mp_face_long.process(rgb)
            if short_result and short_result.detections:
                detections.extend(short_result.detections)
            if long_result and long_result.detections:
                detections.extend(long_result.detections)

            for det in detections:
                bbox = det.location_data.relative_bounding_box
                x = int(max(0.0, bbox.xmin) * rotated.shape[1])
                y = int(max(0.0, bbox.ymin) * rotated.shape[0])
                w = int(min(1.0, bbox.width) * rotated.shape[1])
                h = int(min(1.0, bbox.height) * rotated.shape[0])
                if w <= 0 or h <= 0:
                    continue
                face_area_ratio = (w * h) / float(rotated.shape[0] * rotated.shape[1])
                if face_area_ratio > 0.45:
                    continue
                mapped = self._map_box_to_original(x, y, w, h, angle, width, height)
                all_boxes.append(mapped)

        return all_boxes

    def _detect_faces_haar(self, bgr_array):
        height, width = bgr_array.shape[:2]
        all_boxes = []
        for angle in (0, 90, 180, 270):
            rotated = self._rotate_image(bgr_array, angle)
            gray = cv2.cvtColor(rotated, cv2.COLOR_BGR2GRAY)
            faces = self.face_cascade.detectMultiScale(
                gray,
                scaleFactor=1.08,
                minNeighbors=8,
                minSize=(28, 28),
            )

            for (x, y, w, h) in faces:
                face_area_ratio = (w * h) / float(rotated.shape[0] * rotated.shape[1])
                if face_area_ratio > 0.35:
                    continue

                roi_gray = gray[y:y + h, x:x + w]
                if roi_gray.size == 0:
                    continue
                if not self._has_eyes(roi_gray):
                    continue

                mapped = self._map_box_to_original(x, y, w, h, angle, width, height)
                all_boxes.append(mapped)

        return self._merge_overlapping_boxes(all_boxes)

    def _merge_overlapping_boxes(self, boxes):
        if not boxes:
            return []

        merged = []
        for box in boxes:
            x, y, w, h = box
            x2, y2 = x + w, y + h
            has_merged = False
            for i, (mx, my, mw, mh) in enumerate(merged):
                mx2, my2 = mx + mw, my + mh
                ix1, iy1 = max(x, mx), max(y, my)
                ix2, iy2 = min(x2, mx2), min(y2, my2)
                inter_w, inter_h = max(0, ix2 - ix1), max(0, iy2 - iy1)
                inter = inter_w * inter_h
                union = (w * h) + (mw * mh) - inter
                iou = (inter / union) if union else 0
                if iou > 0.25:
                    nx1, ny1 = min(x, mx), min(y, my)
                    nx2, ny2 = max(x2, mx2), max(y2, my2)
                    merged[i] = (nx1, ny1, nx2 - nx1, ny2 - ny1)
                    has_merged = True
                    break
            if not has_merged:
                merged.append((x, y, w, h))

        return merged

    def anonymize_faces(self, image_file) -> tuple[ContentFile, int]:
        image_file.seek(0)
        original_bytes = image_file.read()
        image_file.seek(0)

        if not self.enabled or self.face_cascade is None:
            original_name = getattr(image_file, "name", "imagem.jpg")
            return ContentFile(original_bytes, name=original_name), 0

        try:
            pil_image = Image.open(BytesIO(original_bytes)).convert("RGB")
            rgb_array = np.array(pil_image)
            bgr_array = cv2.cvtColor(rgb_array, cv2.COLOR_RGB2BGR)
            faces = self._detect_faces(bgr_array)

            for (x, y, w, h) in faces:
                pad_x = int(w * 0.18)
                pad_y = int(h * 0.22)
                x1 = max(0, x - pad_x)
                y1 = max(0, y - pad_y)
                x2 = min(bgr_array.shape[1], x + w + pad_x)
                y2 = min(bgr_array.shape[0], y + h + pad_y)

                roi = bgr_array[y1:y2, x1:x2]
                if roi.size == 0:
                    continue
                blur_kernel = max(31, (min(w, h) // 3) | 1)
                bgr_array[y1:y2, x1:x2] = cv2.GaussianBlur(roi, (blur_kernel, blur_kernel), 0)

            anonymized_rgb = cv2.cvtColor(bgr_array, cv2.COLOR_BGR2RGB)
            anonymized_img = Image.fromarray(anonymized_rgb)

            output = BytesIO()
            anonymized_img.save(output, format="JPEG", quality=90)
            output.seek(0)

            stem = Path(getattr(image_file, "name", "imagem")).stem or "imagem"
            safe_name = f"{stem}.jpg"
            return ContentFile(output.read(), name=safe_name), int(len(faces))
        except Exception:
            logger.exception("Falha ao anonimizar rostos; mantendo imagem original.")
            original_name = getattr(image_file, "name", "imagem.jpg")
            return ContentFile(original_bytes, name=original_name), 0


_face_privacy_service = FacePrivacyService()


def get_face_privacy_service() -> FacePrivacyService:
    return _face_privacy_service
