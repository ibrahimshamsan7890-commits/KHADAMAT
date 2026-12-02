from django.urls import path

from .views import DraftDetailView, DraftListCreateView, SubmitDraftView, SubmittedOrdersView

app_name = "orders"

urlpatterns = [
    path("drafts/", DraftListCreateView.as_view(), name="drafts"),
    path("drafts/<int:draft_id>/", DraftDetailView.as_view(), name="draft-detail"),
    path("drafts/<int:draft_id>/submit/", SubmitDraftView.as_view(), name="draft-submit"),
    path("submitted/", SubmittedOrdersView.as_view(), name="submitted-orders"),
]
