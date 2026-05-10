from django.urls import path

from apps.health.views import HealthCheckView, SystemStatsView

urlpatterns = [
    path("", HealthCheckView.as_view(), name="health-check"),
    path("stats/", SystemStatsView.as_view(), name="system-stats"),
]
