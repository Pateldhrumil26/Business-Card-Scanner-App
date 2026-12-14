export const ALL_PREMIUM_FEATURES: Array<{
  key: string;
  label: string;
  description: string;
}> = [
  {
    key: 'advanced_ai_extraction',
    label: 'Advanced AI Extraction',
    description: 'High-accuracy Gemini AI parsing for multi-person and complex cards',
  },
  {
    key: 'batch_scanning',
    label: 'Batch Scanning',
    description: 'Scan and process multiple business cards in one session',
  },
  {
    key: 'advanced_excel_export',
    label: 'Advanced Excel Export',
    description: 'Export formatted .xlsx spreadsheets for Contacts CRM',
  },
  {
    key: 'premium_analytics',
    label: 'Premium Analytics',
    description: 'Detailed scan & contact activity insights',
  },
  {
    key: 'advanced_contact_filters',
    label: 'Advanced Contact Filters',
    description: 'Filter and sort contacts by company, city, and date',
  },
  {
    key: 'dashboard_customization',
    label: 'Dashboard Customization',
    description: 'Customize dashboard widgets and quick actions',
  },
  {
    key: 'expo_finder_access',
    label: 'Live Business Expo Finder',
    description: 'Discover live Ongoing & Upcoming India business expos and map view',
  },
  {
    key: 'expo_reminders_save',
    label: 'Save Expos & Reminders',
    description: 'Save expos, enable event reminders, and add dates to calendar',
  },
];

export interface SubscriptionPlan {
  id: string;
  name: string;
  description: string;
  monthlyPrice: number;
  annualPrice: number;
  features: string[];
  limits: Record<string, number>;
  isActive: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface CustomerSubscriptionRow {
  subscriptionId: string;
  userId: string;
  customerName: string;
  email: string;
  mobile: string;
  planId: string | null;
  currentPlan: string;
  amountPaid: number;
  billingCycle: string;
  paymentStatus: string;
  subscriptionStatus: string;
  startDate: string | null;
  expiryDate: string | null;
  isManual: boolean;
  createdAt: string;
}

export interface PaymentRecord {
  id: string;
  userId: string;
  customerName: string;
  email: string;
  planId: string | null;
  planName: string;
  billingCycle: string;
  razorpayOrderId: string;
  razorpayPaymentId: string;
  amount: number;
  currency: string;
  paymentMethod: string;
  status: 'created' | 'pending' | 'paid' | 'failed' | 'refunded';
  paidAt: string | null;
  createdAt: string;
}

export interface BillingAuditLog {
  id: string;
  adminUserId: string | null;
  targetUserId: string;
  action: string;
  reason: string;
  oldValues: Record<string, unknown> | null;
  newValues: Record<string, unknown> | null;
  createdAt: string;
}

export interface SubscriptionDashboardStats {
  totalPremiumCustomers: number;
  activeSubscriptions: number;
  expiredSubscriptions: number;
  pendingPayments: number;
  successfulPayments: number;
  failedPayments: number;
  totalRevenue: number;
}
