from django.contrib import admin
from django.conf import settings
from django.conf.urls.static import static
from django.urls import include, path

urlpatterns = [
    path("admin/", admin.site.urls),
    path("api/health/", include("apps.health.urls")),
    path("api/evidence/", include("apps.evidence.urls")),
    path("api/operations/", include("apps.operations.urls")),
    path("api/catalog/", include("apps.catalog.urls")),
    path("api/custody/", include("apps.custody.urls")),
    path("api/documents/", include("apps.documents.urls")),
    path("api/users/", include("apps.users.urls")),
    path("api/auth/", include("apps.users.auth_urls")),
]

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
