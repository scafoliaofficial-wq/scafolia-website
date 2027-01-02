import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/admin_screen.dart';
import '../../core/router.dart' show safeAdminRedirect;
import 'admin_login_page.dart';
import 'admin_shell.dart';
import 'analytics/forecast_page.dart';
import 'campaigns/campaign_editor_page.dart';
import 'campaigns/campaigns_admin_page.dart';
import 'cms/about_admin_page.dart';
import 'cms/amc_admin_page.dart';
import 'cms/cms_home_page.dart';
import 'cms/gallery_admin_page.dart';
import 'cms/hero_admin_page.dart';
import 'cms/home_video_admin_page.dart';
import 'cms/portfolio_admin_page.dart';
import 'cms/site_text_admin_page.dart';
import 'cms/transformations_admin_page.dart';
import 'dashboard/dashboard_page.dart';
import 'inventory/categories_page.dart';
import 'inventory/inventory_page.dart';
import 'inventory/item_form_page.dart';
import 'leads/lead_detail_page.dart';
import 'leads/leads_page.dart';
import 'mfa_pages.dart';
import 'orders/lead_order.dart';
import 'orders/order_detail_page.dart';
import 'orders/orders_page.dart';
import 'quotations/clients_page.dart';
import 'quotations/quotation_detail_page.dart';
import 'quotations/quotation_editor_page.dart';
import 'quotations/quotations_page.dart';
import 'reviews/admin_reviews_page.dart';

// This library is imported with `deferred as admin` in core/router.dart, so
// everything it imports is downloaded only when an admin page is first opened.
// Nothing outside the admin area may import these files directly, or the
// compiler would put them back into the main download.

/// The side-nav frame around signed-in admin pages.
Widget buildAdminShell(String location, Widget child) =>
    AdminShell(location: location, child: child);

/// The widget for [screen], reading ids and query values from [state].
Widget buildAdminScreen(AdminScreen screen, GoRouterState state) {
  final from = safeAdminRedirect(state.uri.queryParameters['from']);
  switch (screen) {
    case AdminScreen.login:
      return AdminLoginPage(redirectTo: from);
    case AdminScreen.mfaChallenge:
      return MfaChallengePage(redirectTo: from);
    case AdminScreen.mfaEnroll:
      return MfaEnrollPage(redirectTo: from);
    case AdminScreen.dashboard:
      return const DashboardPage();
    case AdminScreen.inventory:
      return const InventoryPage();
    case AdminScreen.inventoryNew:
      return const ItemFormPage();
    case AdminScreen.inventoryCategories:
      return const CategoriesPage();
    case AdminScreen.inventoryForecast:
      return const ForecastPage();
    case AdminScreen.inventoryItem:
      return ItemFormPage(itemId: state.pathParameters['id']);
    case AdminScreen.leads:
      return const LeadsPage();
    case AdminScreen.leadDetail:
      return LeadDetailPage(leadId: state.pathParameters['id']!);
    case AdminScreen.orders:
      return const OrdersPage();
    case AdminScreen.orderNew:
      return NewOrderPage(leadId: state.uri.queryParameters['lead']);
    case AdminScreen.orderDetail:
      return OrderDetailPage(orderId: state.pathParameters['id']!);
    case AdminScreen.quotations:
      return const QuotationsPage();
    case AdminScreen.quotationNew:
      return QuotationEditorPage(
        // A fresh form for each starting point.
        key: ValueKey(state.uri.toString()),
        copyId: state.uri.queryParameters['copy'],
        clientId: state.uri.queryParameters['client'],
      );
    case AdminScreen.quotationClients:
      return const ClientsPage();
    case AdminScreen.quotationDetail:
      return QuotationDetailPage(id: state.pathParameters['id']!);
    case AdminScreen.quotationEdit:
      return QuotationEditorPage(
        key: ValueKey(state.uri.toString()),
        id: state.pathParameters['id'],
      );
    case AdminScreen.reviews:
      return const AdminReviewsPage();
    case AdminScreen.campaigns:
      return const CampaignsAdminPage();
    case AdminScreen.campaignNew:
      return const CampaignEditorPage();
    case AdminScreen.campaignEdit:
      return CampaignEditorPage(id: state.pathParameters['id']);
    case AdminScreen.cms:
      return const CmsHomePage();
    case AdminScreen.cmsAbout:
      return const AboutAdminPage();
    case AdminScreen.cmsPortfolio:
      return const PortfolioAdminPage();
    case AdminScreen.cmsGallery:
      return const GalleryAdminPage();
    case AdminScreen.cmsAmc:
      return const AmcAdminPage();
    case AdminScreen.cmsTransformations:
      return const TransformationsAdminPage();
    case AdminScreen.cmsHomeVideo:
      return const HomeVideoAdminPage();
    case AdminScreen.cmsHero:
      return const HeroAdminPage();
    case AdminScreen.cmsText:
      return const SiteTextAdminPage();
  }
}
