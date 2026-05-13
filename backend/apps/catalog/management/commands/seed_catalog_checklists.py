from django.core.management.base import BaseCommand

from apps.catalog.models import DynamicFormTemplate, ObjectCategory


DROGAS_CHECKLIST = {
    "version": 1,
    "sections": [
        {
            "id": "sec_drogas_1",
            "titulo": "Identificação da Substância",
            "descricao": "Dados sobre a natureza e forma do material apreendido.",
            "perguntas": [
                {
                    "id": "q_drogas_tipo",
                    "tipo": "singlechoice",
                    "opcoes": [
                        "Maconha",
                        "Cocaína",
                        "Crack",
                        "Ecstasy/MDMA",
                        "LSD",
                        "Skunk",
                        "Haxixe",
                        "Outra",
                    ],
                    "titulo": "Tipo de Substância",
                    "followups": [],
                    "obrigatoria": True,
                },
                {
                    "id": "q_drogas_forma",
                    "tipo": "singlechoice",
                    "opcoes": [
                        "Tijolo/Tablete",
                        "Pó",
                        "Pedra",
                        "Líquido",
                        "Selos/Papel",
                        "Comprimidos",
                        "Planta/In Natura",
                    ],
                    "titulo": "Forma de Apresentação",
                    "followups": [],
                    "obrigatoria": True,
                },
                {
                    "id": "q_drogas_embalagem",
                    "tipo": "multiplechoice",
                    "opcoes": [
                        "Plástico filme",
                        "Saco zip-lock",
                        "Papelotes",
                        "Fita isolante",
                        "Potes",
                        "Sem embalagem",
                    ],
                    "titulo": "Tipo de Embalagem/Acondicionamento",
                    "followups": [],
                    "obrigatoria": False,
                },
            ],
        },
        {
            "id": "sec_drogas_2",
            "titulo": "Quantificação e Pesagem",
            "descricao": "Valores aproximados constatados no local.",
            "perguntas": [
                {
                    "id": "q_drogas_peso",
                    "tipo": "number",
                    "opcoes": [],
                    "titulo": "Peso Bruto Aproximado (em gramas)",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_drogas_unidades",
                    "tipo": "number",
                    "opcoes": [],
                    "titulo": "Quantidade de Unidades (se aplicável)",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_drogas_balanca",
                    "tipo": "yesno",
                    "opcoes": [],
                    "titulo": "Havia balança de precisão junto ao material?",
                    "followups": [],
                    "obrigatoria": False,
                },
            ],
        },
        {
            "id": "sec_drogas_3",
            "titulo": "Características Visuais",
            "descricao": "Marcas e sinais que auxiliam na origem.",
            "perguntas": [
                {
                    "id": "q_drogas_logotipo",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "Logotipos, Marcas ou Inscrições na embalagem/droga",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_drogas_cor",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "Coloração Predominante",
                    "followups": [],
                    "obrigatoria": False,
                },
            ],
        },
        {
            "id": "sec_drogas_4",
            "titulo": "Circunstâncias e Local",
            "descricao": "",
            "perguntas": [
                {
                    "id": "q_drogas_local",
                    "tipo": "longtext",
                    "opcoes": [],
                    "titulo": "Local exato onde estava oculto",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_drogas_obs",
                    "tipo": "longtext",
                    "opcoes": [],
                    "titulo": "Observações Adicionais",
                    "followups": [],
                    "obrigatoria": False,
                },
            ],
        },
    ],
}


INFORMATICA_CHECKLIST = {
    "version": 1,
    "sections": [
        {
            "id": "sec_1778194304803",
            "titulo": " Identificação do Dispositivo",
            "descricao": "Dados técnicos para individualização do aparelho.",
            "perguntas": [
                {
                    "id": "q_1778194354582_0",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "Marca / Fabricante (Ex: Apple, Samsung, Xiaomi)",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778194381884_1",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "Modelo (Ex: iPhone 13, Galaxy S21)",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778194384517_2",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "Cor do aparelho",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778194389021_3",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "Número de Série (SN)",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778194415284_4",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "IMEI 1 (Pode ser consultado na carcaça ou via *#06#)",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778194452680_5",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "IMEI 2 (Se houver)",
                    "followups": [],
                    "obrigatoria": False,
                },
            ],
        },
        {
            "id": "sec_1778194466565",
            "titulo": "Estado Físico e Acessórios",
            "descricao": "",
            "perguntas": [
                {
                    "id": "q_1778194484929_0",
                    "tipo": "singlechoice",
                    "opcoes": ["Íntegra", "Trincada", "Quebrada", "Manchada"],
                    "titulo": "Estado da tela",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778194516557_1",
                    "tipo": "multiplechoice",
                    "opcoes": [
                        "Arranhões leves",
                        "Amassados na carcaça",
                        "Botões faltando",
                        "Entrada de carga danificada",
                        "Marcas de oxidação/água",
                    ],
                    "titulo": "Danos externos visíveis",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778194594950_2",
                    "tipo": "yesno",
                    "opcoes": [],
                    "titulo": "Possui capa de proteção?",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778194603301_3",
                    "tipo": "yesno",
                    "opcoes": [],
                    "titulo": "Possui cartão de memória (MicroSD) inserido?",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778194613933_4",
                    "tipo": "number",
                    "opcoes": [],
                    "titulo": "Quantidade de chips (SIM cards) presentes no aparelho",
                    "followups": [],
                    "obrigatoria": False,
                },
            ],
        },
        {
            "id": "sec_1778194635077",
            "titulo": "Acesso e Segurança",
            "descricao": "",
            "perguntas": [
                {
                    "id": "q_1778194655861_0",
                    "tipo": "singlechoice",
                    "opcoes": ["Ligado", "Desligado", "Descarregado/Sem bateria"],
                    "titulo": "Status de energia",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778194691685_1",
                    "tipo": "yesno",
                    "opcoes": [],
                    "titulo": "O dispositivo possui bloqueio de tela do tipo Senha ou PIN?",
                    "followups": [
                        {
                            "id": "fq_1778194698965",
                            "tipo": "shorttext",
                            "opcoes": [],
                            "titulo": "Senha ou PIN informado pelo alvo",
                            "followups": [],
                            "obrigatoria": False,
                        }
                    ],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778430152187_2",
                    "tipo": "yesno",
                    "opcoes": [],
                    "titulo": "O dispositivo possui bloqueio de tela do tipo Padrão?",
                    "followups": [
                        {
                            "id": "fq_1778443529700",
                            "tipo": "pattern",
                            "opcoes": [],
                            "titulo": "Padrão",
                            "followups": [],
                            "obrigatoria": False,
                        }
                    ],
                    "obrigatoria": False,
                },
            ],
        },
        {
            "id": "sec_1778194817037",
            "titulo": "Observações Relevantes e Local de Encontro",
            "descricao": "",
            "perguntas": [
                {
                    "id": "q_1778194852749_0",
                    "tipo": "longtext",
                    "opcoes": [],
                    "titulo": "Local de encontro",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_1778194867660_1",
                    "tipo": "longtext",
                    "opcoes": [],
                    "titulo": "Observações",
                    "followups": [],
                    "obrigatoria": False,
                },
            ],
        },
    ],
}


VEICULOS_CHECKLIST = {
    "version": 1,
    "sections": [
        {
            "id": "sec_carro_1",
            "titulo": "Identificação do Veículo",
            "descricao": "Dados técnicos para individualização do bem.",
            "perguntas": [
                {
                    "id": "q_carro_marca",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "Marca / Fabricante",
                    "followups": [],
                    "obrigatoria": True,
                },
                {
                    "id": "q_carro_modelo",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "Modelo e Versão",
                    "followups": [],
                    "obrigatoria": True,
                },
                {
                    "id": "q_carro_placa",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "Placa",
                    "followups": [],
                    "obrigatoria": True,
                },
                {
                    "id": "q_carro_chassi",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "Número do Chassi (VIN)",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_carro_cor",
                    "tipo": "shorttext",
                    "opcoes": [],
                    "titulo": "Cor",
                    "followups": [],
                    "obrigatoria": True,
                },
            ],
        },
        {
            "id": "sec_carro_2",
            "titulo": "Estado e Danos",
            "descricao": "Registro da condição física no momento da apreensão.",
            "perguntas": [
                {
                    "id": "q_carro_conservacao",
                    "tipo": "singlechoice",
                    "opcoes": ["Ótimo", "Bom", "Regular", "Ruim (Batido)", "Sucata"],
                    "titulo": "Estado Geral de Conservação",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_carro_danos",
                    "tipo": "multiplechoice",
                    "opcoes": [
                        "Amassados",
                        "Arranhões",
                        "Vidro quebrado",
                        "Pneu furado",
                        "Sem danos visíveis",
                    ],
                    "titulo": "Danos Externos Visíveis",
                    "followups": [],
                    "obrigatoria": False,
                },
            ],
        },
        {
            "id": "sec_carro_3",
            "titulo": "Acessórios e Pertences",
            "descricao": "",
            "perguntas": [
                {
                    "id": "q_carro_chave",
                    "tipo": "yesno",
                    "opcoes": [],
                    "titulo": "A chave foi apreendida?",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_carro_documento",
                    "tipo": "yesno",
                    "opcoes": [],
                    "titulo": "O CRLV físico estava no veículo?",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_carro_objetos",
                    "tipo": "longtext",
                    "opcoes": [],
                    "titulo": "Objetos de valor no interior do veículo",
                    "followups": [],
                    "obrigatoria": False,
                },
            ],
        },
        {
            "id": "sec_carro_4",
            "titulo": "Local e Observações",
            "descricao": "",
            "perguntas": [
                {
                    "id": "q_carro_local",
                    "tipo": "longtext",
                    "opcoes": [],
                    "titulo": "Endereço/Local da Apreensão",
                    "followups": [],
                    "obrigatoria": False,
                },
                {
                    "id": "q_carro_obs",
                    "tipo": "longtext",
                    "opcoes": [],
                    "titulo": "Observações Periciais/Operacionais",
                    "followups": [],
                    "obrigatoria": False,
                },
            ],
        },
    ],
}


SEED_DATA = [
    {
        "category_name": "Entorpecentes",
        "category_description": "Categoria para registro de substâncias entorpecentes apreendidas.",
        "form_name": "Checklist de Entorpecentes",
        "form_description": "Checklist padrão para apreensão de entorpecentes.",
        "estrutura_json": DROGAS_CHECKLIST,
    },
    {
        "category_name": "Veículos",
        "category_description": "Categoria para registro de veículos apreendidos.",
        "form_name": "Checklist de Veículos",
        "form_description": "Checklist padrão para apreensão de veículos.",
        "estrutura_json": VEICULOS_CHECKLIST,
    },
    {
        "category_name": "Informática",
        "category_description": "Categoria para registro de dispositivos e equipamentos de informática.",
        "form_name": "Checklist de Informática",
        "form_description": "Checklist padrão para apreensão de dispositivos eletrônicos.",
        "estrutura_json": INFORMATICA_CHECKLIST,
    },
]


class Command(BaseCommand):
    help = "Cria/atualiza categorias e checklists padrão do catálogo."

    def handle(self, *args, **options):
        for item in SEED_DATA:
            category, category_created = ObjectCategory.objects.update_or_create(
                name=item["category_name"],
                defaults={
                    "description": item["category_description"],
                    "is_active": True,
                },
            )

            _, form_created = DynamicFormTemplate.objects.update_or_create(
                category=category,
                name=item["form_name"],
                versao=1,
                defaults={
                    "description": item["form_description"],
                    "estrutura_json": item["estrutura_json"],
                    "is_default": True,
                    "is_active": True,
                },
            )

            category_status = "criada" if category_created else "atualizada"
            form_status = "criado" if form_created else "atualizado"
            self.stdout.write(
                self.style.SUCCESS(
                    f"Categoria '{category.name}' {category_status}; checklist '{item['form_name']}' {form_status}."
                )
            )

        self.stdout.write(self.style.SUCCESS("Seed de categorias e checklists concluído com sucesso."))
