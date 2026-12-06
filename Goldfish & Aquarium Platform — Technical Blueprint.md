# **High-Level Architecture & Technical Blueprint**

# **Enterprise Architecture for Goldfish & Aquarium Web Platform and Admin Portal**

## **Executive Summary**

This specification defines the system architecture, data models, integration workflows, and administrative controls for a high-performance Goldfish & Aquarium public web application paired with an operational single-admin management portal. The solution leverages a modern client runtime backed by Supabase infrastructure to deliver near-instantaneous mobile browsing, direct-to-WhatsApp order fulfillment, dynamic content management, and robust inventory analytics.

# **1\. System Architecture & Tech Stack**

| Layer | Technology | Key Capabilities & Architecture Decisions |
| :---- | :---- | :---- |
| **Client Frontend** | Flutter Web / Modern PWA | Mobile-first responsive presentation engine compiled for sub-second first contentful paint (FCP). Implements fluid touch gesture handling for image carousels, responsive desktop breakpoints, client-side route caching, and zero-runtime dependency bloat. |
| **Backend & Database** | Supabase (PostgreSQL 15+) | Enterprise relational storage engine providing strict transactional integrity, native Row-Level Security (RLS) enforcement, Supabase Auth tokens, and real-time WebSocket state change broadcast. |
| **Serverless Compute** | Supabase Edge Functions | Deno-based edge runtime executing latency-critical automation, including WhatsApp webhook verification, receipt generation, and webhook triggers. |
| **Storage & Media** | Supabase Storage Buckets | S3-compatible asset store integrated with an automated edge/client image processing pipeline (WebP conversion, adaptive downscaling, lossless metadata removal). |

## **Media Ingestion Pipeline**

1. **Client Capture:** User or admin selects high-resolution raw media (e.g., up to 25MB DSLR tank captures).  
2. **Local Pre-Processing:** Browser/PWA client executes canvas-based downsampling to a maximum bounding box of 1600px width/height while converting image matrices to WebP at \~80% quality.  
3. **Optimized Transfer:** Downscaled binaries (typically reduced by 85–92% to \<400KB) are transmitted directly to the designated Supabase bucket via pre-signed session tokens.  
4. **Edge CDN Delivery:** Assets are cached aggressively at the network edge with immutable cache-control headers, guaranteeing high-speed worldwide delivery.

# **2\. Authentication & Security Model**

The security model implements a zero-trust boundary separating public browsing interactions from administrative mutations, enforced fundamentally at the database level.

## **Access Control Matrix**

| User Class | Scope | Permitted Actions | Enforced Mechanism |
| :---- | :---- | :---- | :---- |
| **Public Visitor** | Unauthenticated | • Read published catalog items and variants• Read founder profile, portfolio showcases, and AMCs• Read approved customer reviews (`status = 'approved'`)• Read global dynamic theme configuration• Insert new contact inquiries and callback requests• Insert pending reviews (`status = 'pending'`) | PostgreSQL RLS (`anon` role policies) |
| **Platform Administrator** | Authenticated (Single UID) | • Full CRUD across all tables (Inventory, Leads, CMS, Reviews, Theme)• Atomic inventory adjustments and ledger balance updates• Review approval and moderation toggles• Global system configuration overrides | PostgreSQL RLS (`auth.uid() = admin_uuid`) \+ MFA |

## **Row-Level Security Configuration**

```
-- Public Read Access: Only published livestock/dry goods catalog items
CREATE POLICY "Public Read Catalog"
ON public.catalog_items
FOR SELECT
TO anon, authenticated
USING (is_published = true);

-- Public Write Access: Allow inquiries without reading existing submissions
CREATE POLICY "Public Insert Leads"
ON public.client_inquiries
FOR INSERT
TO anon
WITH CHECK (true);

-- Admin Comprehensive Access: Restricted strictly to designated administrative UID
CREATE POLICY "Admin All Access"
ON public.catalog_items
FOR ALL
TO authenticated
USING (auth.uid() = '00000000-0000-0000-0000-000000000000'::uuid)
WITH CHECK (auth.uid() = '00000000-0000-0000-0000-000000000000'::uuid);
```

# **3\. Smart Inventory Management & Predictive Analytics**

The inventory engine handles both standard retail accessories and biological assets with unique commercial attributes, while obscuring internal operational stock counts from the public interface.

## **Catalog & Livestock Modeling**

* **Dry Goods & Accessories:** Standard SKU modeling with explicit unit pricing, fixed packaging specifications, and barcode tracking.  
* **Live Biological Specimens:** Variant-based pricing matrices accommodating development stages:  
  * Size classifications: 2-inch juvenile, 3.5-inch sub-adult, 5-inch+ select adult, or mated pair combinations.  
  * Pricing flexibility: Discrete numeric rates or toggled flags for "Price on Request" (POR) applied to high-grade competitive specimens (e.g., show-grade Orandas, Ranchus).  
  * Qualitative trust badges: Dynamic visual tags including *Quarantined (30-Day Protocol)*, *Captive-Bred*, and *Limited Import Batch*.  
* **Abstraction of Public Stock:** The public API exposes only binary or categorical availability statuses (`In Stock`, `Low Stock`, `Out of Stock`). Exact integer units on hand remain strictly confined to the protected admin schema.

## **Predictive Stock Analytics**

The system calculates inventory exhaustion dates dynamically within the administrative dashboard:

1. **Velocity Calculation:** Calculates rolling moving averages across both 7-day (\$V\_7\$) and 30-day (\$V\_{30}\$) operational windows:  
   \$\$V \= \\frac{\\sum\_{i=1}^{n} \\text{Units Sold}\_i}{n}\$\$  
2. **Days Until Stockout (DSO):** Evaluates remaining units (\$S\_{current}\$) against weighted sales velocity:  
   \$\$\\text{DSO} \= \\frac{S\_{current}}{(0.7 \\cdot V\_7) \+ (0.3 \\cdot V\_{30})}\$\$  
3. **Reorder Quantity Recommendations:** Suggests restocking volumes based on supplier lead times (\$L\_{days}\$) and safety buffer margins (\$B\_{safety}\$):  
   \$\$\\text{Restock Qty} \= (V \\cdot L\_{days}) \+ B\_{safety} \- S\_{current}\$\$

# **4\. WhatsApp Billing & Inventory Sync Workflow**

To eliminate friction in specialized live animal commerce, order routing bridges web cart assembly with asynchronous chat-based closing and atomic inventory synchronization.

## **Workflow Pipeline**

```
[Visitor Web Client]
        │
        ▼ (Builds Cart/Inquiry)
[Generate Formatted Link] ──> wa.me/1234567890?text=ORDER_ENCODED
        │
        ▼
[WhatsApp Business Interface] ──> Admin confirms terms, pricing & shipping
        │
        ▼
[Admin Portal Dashboard] ──> Admin triggers "Confirm & Fulfill Order"
        │
        ├──> Atomic Database Execution (decrement_stock_atomic RPC)
        └──> Digital Receipt Generation (URL payload returned for WhatsApp dispatch)
```

## **Transactional Atomic Decrement RPC**

To prevent race conditions during manual settlement, updates are processed inside an isolated PostgreSQL transaction block:

```
CREATE OR REPLACE FUNCTION decrement_stock_atomic(
  p_item_id UUID,
  p_variant_id UUID,
  p_quantity INT
) RETURNS BOOLEAN AS $$
DECLARE
  v_current_stock INT;
BEGIN
  -- Row-level locking to guarantee serializability
  IF p_variant_id IS NOT NULL THEN
    SELECT stock_quantity INTO v_current_stock 
    FROM catalog_variants 
    WHERE id = p_variant_id FOR UPDATE;

    IF v_current_stock < p_quantity THEN
      RAISE EXCEPTION 'Insufficient variant inventory: % available, % requested', v_current_stock, p_quantity;
    END IF;

    UPDATE catalog_variants 
    SET stock_quantity = stock_quantity - p_quantity 
    WHERE id = p_variant_id;
  ELSE
    SELECT stock_quantity INTO v_current_stock 
    FROM catalog_items 
    WHERE id = p_item_id FOR UPDATE;

    IF v_current_stock < p_quantity THEN
      RAISE EXCEPTION 'Insufficient master inventory: % available, % requested', v_current_stock, p_quantity;
    END IF;

    UPDATE catalog_items 
    SET stock_quantity = stock_quantity - p_quantity 
    WHERE id = p_item_id;
  END IF;

  RETURN TRUE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
```

# **5\. Client Activity Tracker & Lead Management**

The platform captures high-intent customer requests across primary touchpoints and surfaces them in a structured administrative CRM dashboard.

## **Data Collection Touchpoints**

* **Standard Inquiries:** Comprehensive multi-field submission for bespoke aquarium installations, aquascaping commissions, and specific livestock sourcing.  
* **Quick Callback Drawer:** Persistent, low-friction mobile bottom-sheet collecting minimal viable fields:  
  * Contact Name  
  * WhatsApp Phone Number  
  * Service Category (`Custom Aquarium Build`, `Maintenance/AMC`, `Livestock Sourcing`, `General`)  
  * Preferred Time Slot (`Morning 09:00-12:00`, `Afternoon 12:00-17:00`, `Evening 17:00-20:00`)

## **Lead Pipeline Stages**

```
[Status: NEW] ──> Unread lead logged to Supabase via RLS insert
       │
       ▼
[Status: CONTACTED] ──> Initial WhatsApp outreach initiated via one-click link
       │
       ▼
[Status: QUOTED] ──> Formal proposal/pricing dispatched to client
       │
       ▼
[Status: COMPLETED] ──> Order finalized, deposit secured, or installation scheduled
```

The administrative dashboard maintains an audit trail containing timestamp logs, operator notes, and transition histories for every inbound prospect.

# **6\. Dynamic CMS & Image Optimization**

The dynamic CMS empowers the single administrator to modify non-developer landing content, marketing narrative, and visual showcases on the fly.

## **CMS Modules**

* **Founder & Brand Story:** Configurable bio section, certified curator credentials, milestone counters (e.g., years active, tanks commissioned), and press highlights.  
* **Portfolio Showcase:** Project cards categorized by style (Iwagumi, Dutch Aquascape, Goldfish Biotope, Marine Reef).  
* **Interactive Tank Transformations:** Before/After interactive slider modules pairing baseline restoration conditions (e.g., unmanaged algae, failed filtration) with completed high-clarity restoration results.  
* **Service Tiers (AMC):** Tiered cards detailing Annual Maintenance Contracts (Routine water parameters testing, biological media rejuvenation, canister filter service, substrate vacuuming).

## **Integrated Edge/Client Compression Standard**

* Target Maximum Dimension: 1600px width/height (retaining high DPI fidelity on retina devices).  
* Compression Algorithm: Modern lossy WebP encoder.  
* Quality Target: 80% perceptual index.  
* Stripped Data: Full EXIF, GPS location, and camera hardware metadata removal prior to storage write.

# **7\. Moderated Client Reviews & Testimonials Module**

Client feedback is ingested publicly while maintaining absolute administrative publication control to preserve platform integrity.

```
[Public Visitor Form] 
       │ Submits rating (1-5), city, project type, review body
       ▼
[Database Table: `reviews`] ──> Recorded with default status: 'pending'
       │
       ▼ (Hidden from public queries by RLS rule)
[Admin Verification Portal]
       │
       ├── Accept ──> Update status = 'approved' (Immediately visible publicly)
       └── Reject ──> Update status = 'rejected' or hard delete
```

## **Review Database Schema**

| Column Name | Data Type | Constraints & Defaults | Description |
| :---- | :---- | :---- | :---- |
| `id` | `UUID` | Primary Key, gen\_random\_uuid() | Unique testimonial identifier |
| `created_at` | `TIMESTAMPTZ` | Default now() | Ingestion timestamp |
| `client_name` | `TEXT` | `NOT NULL` | Display name of reviewer |
| `location_city` | `TEXT` | `NOT NULL` | Client's geographical city |
| `service_tag` | `TEXT` | `NOT NULL` | Related purchase (e.g., "Custom 120G Tank") |
| `rating` | `INT` | `CHECK (rating >= 1 AND rating <= 5)` | Quantitative score |
| `comment` | `TEXT` | `NOT NULL` | Testimonial text |
| `status` | `TEXT` | Default 'pending', NOT NULL | State: `'pending'`, `'approved'`, `'rejected'` |

# **8\. Global Dynamic Theme Configuration**

The interface eliminates hard-coded design palettes by coupling styles directly to a centralized PostgreSQL configuration row, instantly updating public and private screens without rebuilds.

## **Architecture**

```
[Supabase: `site_theme_config`] ──(Realtime WebSocket)──> [Public Web App / PWA Client]
              ▲
              │ HTTP PATCH (Admin Portal Palette Switcher)
[Admin Configuration Portal]
```

## **Theme Attributes Schema**

```
CREATE TABLE public.site_theme_config (
  id INT PRIMARY KEY DEFAULT 1,
  theme_name TEXT NOT NULL,
  primary_color TEXT NOT NULL,       -- Primary brand buttons, accents, icons (e.g., #0284C7)
  primary_hover TEXT NOT NULL,       -- Interactive hover/pressed state (e.g., #0369A1)
  accent_color TEXT NOT NULL,        -- Badges, highlights, callouts (e.g., #F59E0B)
  surface_color TEXT NOT NULL,       -- Background cards and module fills (e.g., #FFFFFF)
  background_color TEXT NOT NULL,    -- Canvas neutral backdrop (e.g., #F8FAFC)
  text_primary TEXT NOT NULL,        -- High-contrast typography (e.g., #0F172A)
  updated_at TIMESTAMPTZ DEFAULT now(),
  CONSTRAINT single_row_check CHECK (id = 1)
);
```

## **Theme Engine Operation**

1. **Initialization:** On initial boot, the Flutter Web / PWA client fetches the singleton record (`id = 1`) and instantiates dynamic design tokens into the root style provider.  
2. **Realtime Subscription:** The client establishes a Supabase Realtime channel listening to table updates on `site_theme_config`.  
3. **Admin Trigger:** When the platform administrator selects an alternate palette preset or submits a custom HEX code, the record is updated.  
4. **Instant Repaint:** The real-time payload triggers a zero-delay repaint across active client viewports globally, requiring neither service worker resets nor code redeployments.

