from rest_framework import viewsets, status, serializers
from rest_framework.decorators import action
from rest_framework.permissions import IsAuthenticated
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response
from django.utils import timezone
from drf_spectacular.utils import OpenApiExample, extend_schema, inline_serializer

from apps.custody.models import SeizureItem, SeizureRecord, SeizureStatus
from apps.custody.permissions import CanApproveSeizureRecord, CanManageSeizureRecord
from apps.custody.serializers import (
    SeizureRecordCloseSerializer,
    SeizureItemSerializer,
    SeizureRecordSerializer,
)
from apps.custody.services.ai_analysis import get_ai_service
from apps.custody.services.privacy import get_face_privacy_service
import json
from asgiref.sync import async_to_sync


class SeizureRecordViewSet(viewsets.ModelViewSet):
    queryset = SeizureRecord.objects.select_related(
        "operation", "suspect", "created_by", "approved_by", "authority_user"
    ).prefetch_related(
        "items__form_template"
    ).order_by("-created_at", "-id")
    serializer_class = SeizureRecordSerializer

    def _apply_autofill_from_relations(self, instance: SeizureRecord) -> None:
        suspect = instance.suspect
        operation = instance.operation
        address_parts = []
        city_value = ""
        if suspect:
            address_parts = [
                suspect.street,
                suspect.number,
                suspect.complement,
                suspect.neighborhood,
                suspect.city,
                suspect.state,
                suspect.cep,
            ]
            city_value = suspect.city or operation.city or ""
        else:
            address_parts = [
                operation.street,
                operation.number,
                operation.complement,
                operation.neighborhood,
                operation.city,
                operation.state,
                operation.cep,
            ]
            city_value = operation.city or ""

        resolved_address = ", ".join([str(p).strip() for p in address_parts if p]) or ""

        changed_fields = []
        if not instance.diligence_city and city_value:
            instance.diligence_city = city_value
            changed_fields.append("diligence_city")
        if not instance.diligence_address_text and resolved_address:
            instance.diligence_address_text = resolved_address
            changed_fields.append("diligence_address_text")
        if not instance.diligence_date and operation.date:
            instance.diligence_date = operation.date
            changed_fields.append("diligence_date")
        if not instance.linked_person_text and suspect and suspect.name:
            instance.linked_person_text = suspect.name
            changed_fields.append("linked_person_text")
        if not instance.team_name_text and suspect and suspect.team:
            instance.team_name_text = suspect.team.name
            changed_fields.append("team_name_text")
        if not instance.authority_name_text and instance.created_by:
            instance.authority_name_text = (
                instance.created_by.get_full_name() or instance.created_by.username or ""
            ).strip() or None
            changed_fields.append("authority_name_text")
        if not instance.authority_registration_text and instance.created_by:
            instance.authority_registration_text = instance.created_by.registration_number or None
            changed_fields.append("authority_registration_text")
        if instance.authority_user is None and instance.created_by:
            instance.authority_user = instance.created_by
            changed_fields.append("authority_user")
        if not instance.officers_json:
            members_qs = operation.members.select_related("user", "team").order_by("user__username")
            if suspect and suspect.team_id:
                members_qs = members_qs.filter(team_id=suspect.team_id)
            officers = []
            for membership in members_qs:
                user = membership.user
                officers.append(
                    {
                        "name": (user.get_full_name() or user.username or "").strip(),
                        "registration_number": user.registration_number or "",
                    }
                )
            if officers:
                instance.officers_json = officers
                changed_fields.append("officers_json")

        if changed_fields:
            instance.save(update_fields=changed_fields + ["updated_at"])

    def get_permissions(self):
        if self.action in {"create", "update", "partial_update", "destroy", "fill_from_last_record"}:
            permission_classes = [IsAuthenticated, CanManageSeizureRecord]
        elif self.action in {"approve", "close", "reject"}:
            permission_classes = [IsAuthenticated, CanApproveSeizureRecord]
        elif self.action == "submit":
            permission_classes = [IsAuthenticated, CanManageSeizureRecord]
        else:
            permission_classes = [IsAuthenticated]
        return [permission() for permission in permission_classes]

    def get_queryset(self):
        queryset = super().get_queryset()
        operation = self.request.query_params.get("operation")
        suspect = self.request.query_params.get("suspect")
        status = self.request.query_params.get("status")
        search = self.request.query_params.get("search")

        if operation:
            queryset = queryset.filter(operation_id=operation)
        if suspect:
            queryset = queryset.filter(suspect_id=suspect)
        if status:
            queryset = queryset.filter(status=status)
        if search:
            queryset = queryset.filter(suspect__name__icontains=search)
        return queryset.order_by("-created_at", "-id")

    def perform_create(self, serializer):
        created_by = self.request.user if self.request.user.is_authenticated else None
        operation = serializer.validated_data.get("operation")
        suspect = serializer.validated_data.get("suspect")
        authority_name = ""
        authority_registration = ""
        if created_by:
            authority_name = (created_by.get_full_name() or created_by.username or "").strip()
            authority_registration = created_by.registration_number or ""

        default_address_parts = []
        default_city = ""
        if suspect:
            default_address_parts = [
                suspect.street,
                suspect.number,
                suspect.complement,
                suspect.neighborhood,
                suspect.city,
                suspect.state,
                suspect.cep,
            ]
            default_city = suspect.city or ""
        elif operation:
            default_address_parts = [
                operation.street,
                operation.number,
                operation.complement,
                operation.neighborhood,
                operation.city,
                operation.state,
                operation.cep,
            ]
            default_city = operation.city or ""

        default_address = ", ".join([str(p).strip() for p in default_address_parts if p]) or ""

        serializer.save(
            created_by=created_by,
            authority_user=created_by,
            authority_name_text=authority_name or None,
            authority_registration_text=authority_registration or None,
            diligence_city=default_city or None,
            diligence_address_text=default_address or None,
            diligence_date=(operation.date if operation else None),
            linked_person_text=(suspect.name if suspect else None),
            team_name_text=(suspect.team.name if suspect and suspect.team else None),
        )

    def perform_update(self, serializer):
        instance = self.get_object()
        if instance.is_locked():
            raise ValidationError("Não é permitido alterar um auto encerrado.")
        serializer.save()

    def perform_destroy(self, instance):
        if instance.is_locked():
            raise ValidationError("Não é permitido remover um auto em revisão ou encerrado.")
        instance.delete()

    def retrieve(self, request, *args, **kwargs):
        instance = self.get_object()
        serializer = self.get_serializer(instance)
        return Response(serializer.data)

    @action(detail=True, methods=["post"])
    def submit(self, request, pk=None):
        seizure_record = self.get_object()
        self.check_object_permissions(request, seizure_record)
        if seizure_record.operation.is_closed:
            raise ValidationError("Não é permitido finalizar auto de operação encerrada.")
        if seizure_record.status != SeizureStatus.DRAFT:
            raise ValidationError("Apenas autos em rascunho podem ser enviados para revisão.")

        seizure_record.status = SeizureStatus.REVIEW
        seizure_record.approved_by = None
        seizure_record.closed_at = None
        seizure_record.save(update_fields=["status", "approved_by", "closed_at", "updated_at"])
        return Response(self.get_serializer(seizure_record).data)

    @action(detail=True, methods=["post"])
    def approve(self, request, pk=None):
        seizure_record = self.get_object()
        self.check_object_permissions(request, seizure_record)
        serializer = SeizureRecordCloseSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        if seizure_record.status != SeizureStatus.REVIEW:
            raise ValidationError("Apenas autos em revisão podem ser aprovados.")
        missing_fields = seizure_record.missing_required_pdf_fields()
        if missing_fields:
            raise ValidationError(
                {
                    "detail": "Campos obrigatórios do PDF não preenchidos.",
                    "missing_fields": missing_fields,
                }
            )

        seizure_record.status = SeizureStatus.CLOSED
        seizure_record.closed_at = seizure_record.closed_at or timezone.now()
        seizure_record.approved_by = request.user
        seizure_record.save(update_fields=["status", "closed_at", "approved_by", "updated_at"])
        return Response(self.get_serializer(seizure_record).data)

    @extend_schema(
        summary="Encerrar auto",
        description="Alias da ação de aprovação do auto de apreensão.",
        request=SeizureRecordCloseSerializer,
        responses={200: SeizureRecordSerializer},
    )
    @action(detail=True, methods=["post"])
    def close(self, request, pk=None):
        return self.approve(request, pk=pk)

    @action(detail=True, methods=["post"])
    def reject(self, request, pk=None):
        seizure_record = self.get_object()
        self.check_object_permissions(request, seizure_record)
        if seizure_record.status != SeizureStatus.REVIEW:
            raise ValidationError("Apenas autos em revisão podem ser reprovados.")

        seizure_record.status = SeizureStatus.DRAFT
        seizure_record.approved_by = None
        seizure_record.closed_at = None
        seizure_record.save(update_fields=["status", "approved_by", "closed_at", "updated_at"])
        return Response(self.get_serializer(seizure_record).data)

    @action(detail=True, methods=["post"])
    def fill_from_last_record(self, request, pk=None):
        seizure_record = self.get_object()
        self.check_object_permissions(request, seizure_record)
        if seizure_record.is_locked():
            raise ValidationError("Não é permitido preencher dados em auto encerrado.")

        fields_to_copy = [
            "warrant_number",
            "issuing_court",
            "judge_name",
        ]

        previous_records = (
            SeizureRecord.objects.filter(operation=seizure_record.operation)
            .exclude(pk=seizure_record.pk)
            .order_by("-created_at", "-id")
        )
        if not previous_records.exists():
            raise ValidationError("Nenhum auto anterior encontrado para esta operação.")

        previous_with_data = None
        for candidate in previous_records:
            if any(getattr(candidate, field_name) not in (None, "", [], {}) for field_name in fields_to_copy):
                previous_with_data = candidate
                break

        if previous_with_data is None:
            raise ValidationError(
                "Encontramos um auto anterior, mas ele não possui dados reaproveitáveis nesses campos."
            )

        for field_name in fields_to_copy:
            setattr(seizure_record, field_name, getattr(previous_with_data, field_name))

        seizure_record.save(update_fields=fields_to_copy + ["updated_at"])
        return Response(self.get_serializer(seizure_record).data)


class SeizureItemViewSet(viewsets.ModelViewSet):
    queryset = SeizureItem.objects.select_related(
        "seizure_record",
        "form_template",
        "seizure_record__operation",
        "seizure_record__suspect",
    ).order_by("-created_at", "-id")
    serializer_class = SeizureItemSerializer

    def get_queryset(self):
        queryset = super().get_queryset()
        seizure_record = self.request.query_params.get("seizure_record")
        category = self.request.query_params.get("category")
        identifier = self.request.query_params.get("identifier")

        if seizure_record:
            queryset = queryset.filter(seizure_record_id=seizure_record)
        if category:
            queryset = queryset.filter(form_template__category_id=category)
        if identifier:
            queryset = queryset.filter(identifier__icontains=identifier)

        return queryset.order_by("-created_at", "-id")

    def perform_create(self, serializer):
        seizure_record = serializer.validated_data.get("seizure_record")
        if seizure_record and seizure_record.is_locked():
            raise ValidationError("Não é permitido adicionar itens a um auto em revisão ou encerrado.")

        instance = serializer.save()
        self._handle_attachments(instance)

    def perform_update(self, serializer):
        instance = self.get_object()
        if instance.seizure_record.is_locked():
            raise ValidationError("Não é permitido alterar itens de um auto em revisão ou encerrado.")

        updated_instance = serializer.save()
        self._handle_attachments(updated_instance)

    def _handle_attachments(self, item):
        from apps.custody.models import SeizureItemAttachment
        face_privacy_service = get_face_privacy_service()
        images = self.request.FILES.getlist("images")
        for img in images:
            anonymized_file, _ = face_privacy_service.anonymize_faces(img)
            SeizureItemAttachment.objects.create(item=item, file=anonymized_file)

        remove_ids = self.request.data.get("remove_attachments")
        if remove_ids:
            if isinstance(remove_ids, str):
                remove_ids = remove_ids.split(",")
            elif not isinstance(remove_ids, list):
                remove_ids = [remove_ids]

            SeizureItemAttachment.objects.filter(item=item, id__in=remove_ids).delete()

    @extend_schema(
        summary="Resgatar item para outro auto",
        description="Duplica dados e anexos de um item existente para outro auto de apreensão.",
        request=inline_serializer(
            name="SeizureItemRescueRequest",
            fields={
                "seizure_record": serializers.IntegerField(),
            },
        ),
        responses={201: SeizureItemSerializer},
    )
    @action(detail=True, methods=["post"])
    def rescue(self, request, pk=None):
        """
        Copia os dados e anexos de um item para um novo Auto de Apreensao.
        """
        original_item = self.get_object()
        target_record_id = request.data.get("seizure_record")

        if not target_record_id:
            raise ValidationError("Informe o 'seizure_record' de destino.")

        target_record = SeizureRecord.objects.get(id=target_record_id)
        if target_record.is_locked():
            raise ValidationError("O auto de destino está em revisão ou encerrado.")

        new_item = SeizureItem.objects.create(
            seizure_record=target_record,
            form_template=original_item.form_template,
            identifier=original_item.identifier,
            respostas_json=original_item.respostas_json
        )

        from apps.custody.models import SeizureItemAttachment
        for att in original_item.attachments.all():
            SeizureItemAttachment.objects.create(
                item=new_item,
                file=att.file
            )

        return Response(SeizureItemSerializer(new_item).data, status=status.HTTP_201_CREATED)

    @extend_schema(
        summary="Analisar item com IA",
        description="Executa análise de imagens/anexos e retorna respostas sugeridas para o checklist.",
        request=inline_serializer(
            name="SeizureItemAnalyzeRequest",
            fields={
                "structure": serializers.JSONField(),
                "attachment_ids": serializers.ListField(
                    child=serializers.IntegerField(),
                    required=False,
                ),
                "images": serializers.ListField(
                    child=serializers.FileField(),
                    required=False,
                ),
            },
        ),
        responses={
            200: inline_serializer(
                name="SeizureItemAnalyzeResponse",
                fields={
                    "identifier": serializers.CharField(required=False, allow_blank=True),
                    "respostas": serializers.JSONField(required=False),
                    "followups": serializers.JSONField(required=False),
                    "confidence_level": serializers.FloatField(required=False),
                    "error": serializers.CharField(required=False),
                },
            ),
        },
        examples=[
            OpenApiExample(
                "Resposta da IA",
                value={
                    "identifier": "350123456789012",
                    "respostas": {"marca": "Exemplo"},
                    "followups": {},
                    "confidence_level": 8.6,
                },
                response_only=True,
            )
        ],
    )
    @action(detail=False, methods=["post"])
    def analyze(self, request):
        checklist_structure = request.data.get("structure")
        if isinstance(checklist_structure, str):
            checklist_structure = json.loads(checklist_structure)

        face_privacy_service = get_face_privacy_service()
        images = []
        raw_images = request.FILES.getlist("images")
        for image in raw_images:
            anonymized_file, _ = face_privacy_service.anonymize_faces(image)
            images.append(anonymized_file)

        attachment_ids = request.data.get("attachment_ids")
        if attachment_ids:
            if isinstance(attachment_ids, str):
                attachment_ids = attachment_ids.split(",")

            from apps.custody.models import SeizureItemAttachment
            existing = SeizureItemAttachment.objects.filter(id__in=attachment_ids)
            for att in existing:
                att.file.open("rb")
                anonymized_file, _ = face_privacy_service.anonymize_faces(att.file)
                images.append(anonymized_file)

        if not checklist_structure or not images:
            return Response(
                {"error": "Estrutura do checklist e imagens são obrigatórios."},
                status=status.HTTP_400_BAD_REQUEST
            )

        ai_service = get_ai_service()
        result = async_to_sync(ai_service.analyze_seizure_item)(checklist_structure, images)

        if isinstance(result, dict) and "error" in result:
            return Response(result, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

        return Response(result)

    def _apply_autofill_from_relations(self, instance: SeizureRecord) -> None:
        suspect = instance.suspect
        operation = instance.operation
        address_parts = []
        city_value = ""
        if suspect:
            address_parts = [
                suspect.street,
                suspect.number,
                suspect.complement,
                suspect.neighborhood,
                suspect.city,
                suspect.state,
                suspect.cep,
            ]
            city_value = suspect.city or operation.city or ""
        else:
            address_parts = [
                operation.street,
                operation.number,
                operation.complement,
                operation.neighborhood,
                operation.city,
                operation.state,
                operation.cep,
            ]
            city_value = operation.city or ""

        resolved_address = ", ".join([str(p).strip() for p in address_parts if p]) or ""

        if not instance.diligence_city and city_value:
            instance.diligence_city = city_value
        if not instance.diligence_address_text and resolved_address:
            instance.diligence_address_text = resolved_address
        if not instance.diligence_date and operation.date:
            instance.diligence_date = operation.date
        if not instance.linked_person_text and suspect and suspect.name:
            instance.linked_person_text = suspect.name
        if not instance.team_name_text and suspect and suspect.team:
            instance.team_name_text = suspect.team.name
        if not instance.authority_name_text and instance.created_by:
            instance.authority_name_text = (
                instance.created_by.get_full_name() or instance.created_by.username or ""
            ).strip() or None
        if not instance.authority_registration_text and instance.created_by:
            instance.authority_registration_text = instance.created_by.registration_number or None
        if instance.authority_user is None and instance.created_by:
            instance.authority_user = instance.created_by

        instance.save(update_fields=[
            "diligence_city",
            "diligence_address_text",
            "diligence_date",
            "linked_person_text",
            "team_name_text",
            "authority_name_text",
            "authority_registration_text",
            "authority_user",
            "updated_at",
        ])
