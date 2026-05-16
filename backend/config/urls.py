from django.contrib import admin
from django.conf import settings
from django.conf.urls.static import static
from django.urls import include, path
from drf_spectacular.views import SpectacularAPIView, SpectacularRedocView, SpectacularSwaggerView

urlpatterns = [
    path("admin/", admin.site.urls),
    path("api/schema/", SpectacularAPIView.as_view(), name="schema"),
    path("api/docs/", SpectacularSwaggerView.as_view(url_name="schema"), name="swagger-ui"),
    path("api/redoc/", SpectacularRedocView.as_view(url_name="schema"), name="redoc"),
    path("api/health/", include("apps.health.urls")),
    path("api/operations/", include("apps.operations.urls")),
    path("api/catalog/", include("apps.catalog.urls")),
    path("api/custody/", include("apps.custody.urls")),
    path("api/documents/", include("apps.documents.urls")),
    path("api/users/", include("apps.users.urls")),
    path("api/auth/", include("apps.users.auth_urls")),
]

urlpatterns += static(settings.STATIC_URL, document_root=settings.STATIC_ROOT)
urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
