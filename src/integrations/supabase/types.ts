export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "14.17"
  }
  public: {
    Tables: {
      archives: {
        Row: {
          created_at: string
          created_by: string | null
          created_by_name: string | null
          id: string
          image_base64: string
          name: string | null
          notes: string | null
          warehouse_id: string | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          created_by_name?: string | null
          id?: string
          image_base64: string
          name?: string | null
          notes?: string | null
          warehouse_id?: string | null
        }
        Update: {
          created_at?: string
          created_by?: string | null
          created_by_name?: string | null
          id?: string
          image_base64?: string
          name?: string | null
          notes?: string | null
          warehouse_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "archives_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      audit_logs: {
        Row: {
          action: string
          actor_id: string | null
          actor_name: string | null
          created_at: string
          id: string
          new_data: Json | null
          old_data: Json | null
          record_id: string | null
          table_name: string
        }
        ComputedFields: never
        Insert: {
          action: string
          actor_id?: string | null
          actor_name?: string | null
          created_at?: string
          id?: string
          new_data?: Json | null
          old_data?: Json | null
          record_id?: string | null
          table_name: string
        }
        Update: {
          action?: string
          actor_id?: string | null
          actor_name?: string | null
          created_at?: string
          id?: string
          new_data?: Json | null
          old_data?: Json | null
          record_id?: string | null
          table_name?: string
        }
        Relationships: []
      }
      customer_coil_events: {
        Row: {
          action: string
          actor_id: string
          actor_name: string
          created_at: string
          details: NonNullable<Json>
          id: string
          order_id: string
          warehouse_id: string
        }
        ComputedFields: never
        Insert: {
          action: string
          actor_id: string
          actor_name: string
          created_at?: string
          details: NonNullable<Json>
          id?: string
          order_id: string
          warehouse_id: string
        }
        Update: {
          action?: string
          actor_id?: string
          actor_name?: string
          created_at?: string
          details?: NonNullable<Json>
          id?: string
          order_id?: string
          warehouse_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "customer_coil_events_order_id_fkey"
            columns: ["order_id"]
            isOneToOne: false
            referencedRelation: "customer_coil_orders"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "customer_coil_events_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      customer_coil_orders: {
        Row: {
          code: string
          created_at: string
          created_by: string
          created_by_name: string
          delivered_at: string | null
          flattened_at: string | null
          id: string
          material: string
          notes: string
          output_notes: string
          owner_name: string
          phone: string
          recipient: string
          scrap_notes: string
          scrap_weight: number
          sheets: NonNullable<Json>
          status: string
          thickness: number
          verified_at: string | null
          verified_by_name: string | null
          warehouse_id: string
          weight: number
          width: number
        }
        ComputedFields: never
        Insert: {
          code?: string
          created_at?: string
          created_by: string
          created_by_name: string
          delivered_at?: string | null
          flattened_at?: string | null
          id?: string
          material?: string
          notes?: string
          output_notes?: string
          owner_name: string
          phone?: string
          recipient?: string
          scrap_notes?: string
          scrap_weight?: number
          sheets?: NonNullable<Json>
          status?: string
          thickness: number
          verified_at?: string | null
          verified_by_name?: string | null
          warehouse_id: string
          weight: number
          width: number
        }
        Update: {
          code?: string
          created_at?: string
          created_by?: string
          created_by_name?: string
          delivered_at?: string | null
          flattened_at?: string | null
          id?: string
          material?: string
          notes?: string
          output_notes?: string
          owner_name?: string
          phone?: string
          recipient?: string
          scrap_notes?: string
          scrap_weight?: number
          sheets?: NonNullable<Json>
          status?: string
          thickness?: number
          verified_at?: string | null
          verified_by_name?: string | null
          warehouse_id?: string
          weight?: number
          width?: number
        }
        Relationships: [
          {
            foreignKeyName: "customer_coil_orders_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      daily_reports: {
        Row: {
          created_at: string
          filename: string | null
          generated_at: string | null
          id: string
          last_error: string | null
          page_count: number | null
          pdf_base64: string | null
          report_day: string
          sent_at: string | null
          started_at: string | null
          status: string
          telegram_message_id: number | null
          warehouse_id: string | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          filename?: string | null
          generated_at?: string | null
          id?: string
          last_error?: string | null
          page_count?: number | null
          pdf_base64?: string | null
          report_day: string
          sent_at?: string | null
          started_at?: string | null
          status?: string
          telegram_message_id?: number | null
          warehouse_id?: string | null
        }
        Update: {
          created_at?: string
          filename?: string | null
          generated_at?: string | null
          id?: string
          last_error?: string | null
          page_count?: number | null
          pdf_base64?: string | null
          report_day?: string
          sent_at?: string | null
          started_at?: string | null
          status?: string
          telegram_message_id?: number | null
          warehouse_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "daily_reports_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      finance_accounts: {
        Row: {
          active: boolean
          code: string
          id: string
          kind: string
          name: string
        }
        ComputedFields: never
        Insert: {
          active?: boolean
          code: string
          id?: string
          kind: string
          name: string
        }
        Update: {
          active?: boolean
          code?: string
          id?: string
          kind?: string
          name?: string
        }
        Relationships: []
      }
      finance_documents: {
        Row: {
          amount: number
          code: number
          created_at: string
          created_by: string
          created_by_name: string
          currency: string
          document_day: string
          id: string
          invoice_id: string | null
          kind: string
          notes: string
          party_id: string | null
          request_payload: NonNullable<Json>
          reversal_of: string | null
          warehouse_id: string
        }
        ComputedFields: never
        Insert: {
          amount: number
          code?: never
          created_at?: string
          created_by: string
          created_by_name: string
          currency: string
          document_day: string
          id: string
          invoice_id?: string | null
          kind: string
          notes?: string
          party_id?: string | null
          request_payload: NonNullable<Json>
          reversal_of?: string | null
          warehouse_id: string
        }
        Update: {
          amount?: number
          code?: never
          created_at?: string
          created_by?: string
          created_by_name?: string
          currency?: string
          document_day?: string
          id?: string
          invoice_id?: string | null
          kind?: string
          notes?: string
          party_id?: string | null
          request_payload?: NonNullable<Json>
          reversal_of?: string | null
          warehouse_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "finance_documents_invoice_id_fkey"
            columns: ["invoice_id"]
            isOneToOne: true
            referencedRelation: "invoices"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "finance_documents_party_id_fkey"
            columns: ["party_id"]
            isOneToOne: false
            referencedRelation: "finance_parties"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "finance_documents_reversal_of_fkey"
            columns: ["reversal_of"]
            isOneToOne: true
            referencedRelation: "finance_documents"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "finance_documents_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      finance_lines: {
        Row: {
          account_id: string
          credit: number
          debit: number
          document_id: string
          id: string
          party_id: string | null
        }
        ComputedFields: never
        Insert: {
          account_id: string
          credit?: number
          debit?: number
          document_id: string
          id?: string
          party_id?: string | null
        }
        Update: {
          account_id?: string
          credit?: number
          debit?: number
          document_id?: string
          id?: string
          party_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "finance_lines_account_id_fkey"
            columns: ["account_id"]
            isOneToOne: false
            referencedRelation: "finance_accounts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "finance_lines_document_id_fkey"
            columns: ["document_id"]
            isOneToOne: false
            referencedRelation: "finance_documents"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "finance_lines_party_id_fkey"
            columns: ["party_id"]
            isOneToOne: false
            referencedRelation: "finance_parties"
            referencedColumns: ["id"]
          },
        ]
      }
      finance_parties: {
        Row: {
          active: boolean
          address: string
          created_at: string
          credit_limit: number
          currency: string
          id: string
          kind: string
          name: string
          phone: string
          warehouse_id: string
        }
        ComputedFields: never
        Insert: {
          active?: boolean
          address?: string
          created_at?: string
          credit_limit?: number
          currency?: string
          id?: string
          kind: string
          name: string
          phone?: string
          warehouse_id: string
        }
        Update: {
          active?: boolean
          address?: string
          created_at?: string
          credit_limit?: number
          currency?: string
          id?: string
          kind?: string
          name?: string
          phone?: string
          warehouse_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "finance_parties_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      finance_periods: {
        Row: {
          created_at: string
          from_day: string
          id: string
          locked_by: string
          notes: string
          to_day: string
          warehouse_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          from_day: string
          id?: string
          locked_by: string
          notes?: string
          to_day: string
          warehouse_id: string
        }
        Update: {
          created_at?: string
          from_day?: string
          id?: string
          locked_by?: string
          notes?: string
          to_day?: string
          warehouse_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "finance_periods_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      invoice_items: {
        Row: {
          created_at: string
          id: string
          invoice_id: string
          line_total: number | null
          material: string
          material_spec: string | null
          quantity: number | null
          unit_price: number | null
          weight: number | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          invoice_id: string
          line_total?: number | null
          material: string
          material_spec?: string | null
          quantity?: number | null
          unit_price?: number | null
          weight?: number | null
        }
        Update: {
          created_at?: string
          id?: string
          invoice_id?: string
          line_total?: number | null
          material?: string
          material_spec?: string | null
          quantity?: number | null
          unit_price?: number | null
          weight?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "invoice_items_invoice_id_fkey"
            columns: ["invoice_id"]
            isOneToOne: false
            referencedRelation: "invoices"
            referencedColumns: ["id"]
          },
        ]
      }
      invoices: {
        Row: {
          created_at: string
          created_by: string | null
          created_by_name: string | null
          customer_name: string
          driver_name: string | null
          gross_weight: number | null
          id: string
          invoice_number: string
          net_weight: number | null
          notes: string | null
          priced: boolean
          priced_at: string | null
          priced_by_name: string | null
          priced_total: number | null
          telegram_message_id: number | null
          total: number
          vehicle_number: string | null
          verified: boolean
          verified_at: string | null
          verified_by_name: string | null
          warehouse_id: string | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          created_by_name?: string | null
          customer_name: string
          driver_name?: string | null
          gross_weight?: number | null
          id?: string
          invoice_number?: string
          net_weight?: number | null
          notes?: string | null
          priced?: boolean
          priced_at?: string | null
          priced_by_name?: string | null
          priced_total?: number | null
          telegram_message_id?: number | null
          total?: number
          vehicle_number?: string | null
          verified?: boolean
          verified_at?: string | null
          verified_by_name?: string | null
          warehouse_id?: string | null
        }
        Update: {
          created_at?: string
          created_by?: string | null
          created_by_name?: string | null
          customer_name?: string
          driver_name?: string | null
          gross_weight?: number | null
          id?: string
          invoice_number?: string
          net_weight?: number | null
          notes?: string | null
          priced?: boolean
          priced_at?: string | null
          priced_by_name?: string | null
          priced_total?: number | null
          telegram_message_id?: number | null
          total?: number
          vehicle_number?: string | null
          verified?: boolean
          verified_at?: string | null
          verified_by_name?: string | null
          warehouse_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "invoices_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      manager_bot_drafts: {
        Row: {
          actor_id: string | null
          chat_id: number
          conversation_id: string | null
          created_at: string
          id: string
          ops: NonNullable<Json>
          result: string | null
          status: string
          summary: string
          warehouse_id: string | null
        }
        ComputedFields: never
        Insert: {
          actor_id?: string | null
          chat_id: number
          conversation_id?: string | null
          created_at?: string
          id?: string
          ops: NonNullable<Json>
          result?: string | null
          status?: string
          summary: string
          warehouse_id?: string | null
        }
        Update: {
          actor_id?: string | null
          chat_id?: number
          conversation_id?: string | null
          created_at?: string
          id?: string
          ops?: NonNullable<Json>
          result?: string | null
          status?: string
          summary?: string
          warehouse_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "manager_bot_drafts_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      manager_bot_memory: {
        Row: {
          actor_id: string
          chat_id: number
          content: string
          conversation_id: string
          created_at: string
          id: number
          role: string
          warehouse_id: string
        }
        ComputedFields: never
        Insert: {
          actor_id: string
          chat_id: number
          content: string
          conversation_id: string
          created_at?: string
          id?: never
          role: string
          warehouse_id: string
        }
        Update: {
          actor_id?: string
          chat_id?: number
          content?: string
          conversation_id?: string
          created_at?: string
          id?: never
          role?: string
          warehouse_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "manager_bot_memory_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      manager_bot_settings: {
        Row: {
          actor_id: string | null
          chat_id: number | null
          conversation_id: string
          id: number
          link_code: string
          updated_at: string
          warehouse_id: string | null
        }
        ComputedFields: never
        Insert: {
          actor_id?: string | null
          chat_id?: number | null
          conversation_id?: string
          id?: number
          link_code?: string
          updated_at?: string
          warehouse_id?: string | null
        }
        Update: {
          actor_id?: string | null
          chat_id?: number | null
          conversation_id?: string
          id?: number
          link_code?: string
          updated_at?: string
          warehouse_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "manager_bot_settings_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      material_specs: {
        Row: {
          created_at: string
          id: string
          material_id: string | null
          name: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          material_id?: string | null
          name: string
        }
        Update: {
          created_at?: string
          id?: string
          material_id?: string | null
          name?: string
        }
        Relationships: [
          {
            foreignKeyName: "material_specs_material_id_fkey"
            columns: ["material_id"]
            isOneToOne: false
            referencedRelation: "materials"
            referencedColumns: ["id"]
          },
        ]
      }
      materials: {
        Row: {
          created_at: string
          id: string
          name: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          name: string
        }
        Update: {
          created_at?: string
          id?: string
          name?: string
        }
        Relationships: []
      }
      movements: {
        Row: {
          created_at: string
          created_by: string | null
          created_by_name: string | null
          driver_name: string | null
          id: string
          image_url: string | null
          invoice_number: string | null
          item_count: number
          kind: Database["public"]["Enums"]["movement_kind"]
          material: string
          material_spec: string | null
          notes: string | null
          ownership: Database["public"]["Enums"]["ownership_type"]
          party_name: string | null
          qr_code: string
          return_of: string | null
          return_reason: string | null
          rolling_job_id: string | null
          source_movement_id: string | null
          stock_class: string
          transfer_id: string | null
          updated_at: string
          vehicle_number: string | null
          verified: boolean
          verified_at: string | null
          verified_by_name: string | null
          warehouse_id: string | null
          weight: number
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          created_by_name?: string | null
          driver_name?: string | null
          id?: string
          image_url?: string | null
          invoice_number?: string | null
          item_count?: number
          kind: Database["public"]["Enums"]["movement_kind"]
          material: string
          material_spec?: string | null
          notes?: string | null
          ownership: Database["public"]["Enums"]["ownership_type"]
          party_name?: string | null
          qr_code?: string
          return_of?: string | null
          return_reason?: string | null
          rolling_job_id?: string | null
          source_movement_id?: string | null
          stock_class?: string
          transfer_id?: string | null
          updated_at?: string
          vehicle_number?: string | null
          verified?: boolean
          verified_at?: string | null
          verified_by_name?: string | null
          warehouse_id?: string | null
          weight: number
        }
        Update: {
          created_at?: string
          created_by?: string | null
          created_by_name?: string | null
          driver_name?: string | null
          id?: string
          image_url?: string | null
          invoice_number?: string | null
          item_count?: number
          kind?: Database["public"]["Enums"]["movement_kind"]
          material?: string
          material_spec?: string | null
          notes?: string | null
          ownership?: Database["public"]["Enums"]["ownership_type"]
          party_name?: string | null
          qr_code?: string
          return_of?: string | null
          return_reason?: string | null
          rolling_job_id?: string | null
          source_movement_id?: string | null
          stock_class?: string
          transfer_id?: string | null
          updated_at?: string
          vehicle_number?: string | null
          verified?: boolean
          verified_at?: string | null
          verified_by_name?: string | null
          warehouse_id?: string | null
          weight?: number
        }
        Relationships: [
          {
            foreignKeyName: "movements_return_of_fkey"
            columns: ["return_of"]
            isOneToOne: false
            referencedRelation: "movements"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "movements_rolling_job_id_fkey"
            columns: ["rolling_job_id"]
            isOneToOne: false
            referencedRelation: "rolling_jobs"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "movements_source_movement_id_fkey"
            columns: ["source_movement_id"]
            isOneToOne: false
            referencedRelation: "movements"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "movements_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      offline_code_aliases: {
        Row: {
          code: string
          entity_id: string
          entity_type: string
          official_code: string
          user_id: string
          warehouse_id: string
        }
        ComputedFields: never
        Insert: {
          code: string
          entity_id: string
          entity_type: string
          official_code: string
          user_id: string
          warehouse_id: string
        }
        Update: {
          code?: string
          entity_id?: string
          entity_type?: string
          official_code?: string
          user_id?: string
          warehouse_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "offline_code_aliases_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      offline_deliveries: {
        Row: {
          batch_key: string
          created_at: string
          filename: string
          pdf_base64: string
          report_day: string
          status: string
          user_id: string
          warehouse_id: string
        }
        ComputedFields: never
        Insert: {
          batch_key: string
          created_at?: string
          filename: string
          pdf_base64: string
          report_day: string
          status?: string
          user_id: string
          warehouse_id: string
        }
        Update: {
          batch_key?: string
          created_at?: string
          filename?: string
          pdf_base64?: string
          report_day?: string
          status?: string
          user_id?: string
          warehouse_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "offline_deliveries_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      offline_receipts: {
        Row: {
          committed_at: string
          occurred_at: string
          operation_id: string
          operation_type: string
          payload: NonNullable<Json>
          result: NonNullable<Json>
          user_id: string
          warehouse_id: string
        }
        ComputedFields: never
        Insert: {
          committed_at?: string
          occurred_at: string
          operation_id: string
          operation_type: string
          payload: NonNullable<Json>
          result: NonNullable<Json>
          user_id: string
          warehouse_id: string
        }
        Update: {
          committed_at?: string
          occurred_at?: string
          operation_id?: string
          operation_type?: string
          payload?: NonNullable<Json>
          result?: NonNullable<Json>
          user_id?: string
          warehouse_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "offline_receipts_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      rolling_jobs: {
        Row: {
          consumed_weight: number | null
          created_at: string
          created_by: string | null
          created_by_name: string | null
          id: string
          mode: string | null
          movement_id: string | null
          notes: string | null
          output_weight: number | null
          qr_code: string
          remaining_weight: number | null
          request_id: string | null
          scrap_notes: string | null
          scrap_weight: number | null
          warehouse_id: string | null
        }
        ComputedFields: never
        Insert: {
          consumed_weight?: number | null
          created_at?: string
          created_by?: string | null
          created_by_name?: string | null
          id?: string
          mode?: string | null
          movement_id?: string | null
          notes?: string | null
          output_weight?: number | null
          qr_code: string
          remaining_weight?: number | null
          request_id?: string | null
          scrap_notes?: string | null
          scrap_weight?: number | null
          warehouse_id?: string | null
        }
        Update: {
          consumed_weight?: number | null
          created_at?: string
          created_by?: string | null
          created_by_name?: string | null
          id?: string
          mode?: string | null
          movement_id?: string | null
          notes?: string | null
          output_weight?: number | null
          qr_code?: string
          remaining_weight?: number | null
          request_id?: string | null
          scrap_notes?: string | null
          scrap_weight?: number | null
          warehouse_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "rolling_jobs_movement_id_fkey"
            columns: ["movement_id"]
            isOneToOne: false
            referencedRelation: "movements"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "rolling_jobs_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      rolling_sheets: {
        Row: {
          created_at: string
          id: string
          job_id: string
          length_cm: number | null
          output_movement_id: string | null
          sheet_count: number
          thickness_mm: number | null
          weight_kg: number | null
          width_cm: number | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          job_id: string
          length_cm?: number | null
          output_movement_id?: string | null
          sheet_count?: number
          thickness_mm?: number | null
          weight_kg?: number | null
          width_cm?: number | null
        }
        Update: {
          created_at?: string
          id?: string
          job_id?: string
          length_cm?: number | null
          output_movement_id?: string | null
          sheet_count?: number
          thickness_mm?: number | null
          weight_kg?: number | null
          width_cm?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "rolling_sheets_job_id_fkey"
            columns: ["job_id"]
            isOneToOne: false
            referencedRelation: "rolling_jobs"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "rolling_sheets_output_movement_id_fkey"
            columns: ["output_movement_id"]
            isOneToOne: false
            referencedRelation: "movements"
            referencedColumns: ["id"]
          },
        ]
      }
      staff: {
        Row: {
          active: boolean
          created_at: string
          full_name: string
          id: string
          pin_code: string
          role: Database["public"]["Enums"]["app_role"]
          security_token: string
          warehouse_id: string | null
        }
        ComputedFields: never
        Insert: {
          active?: boolean
          created_at?: string
          full_name: string
          id?: string
          pin_code: string
          role?: Database["public"]["Enums"]["app_role"]
          security_token: string
          warehouse_id?: string | null
        }
        Update: {
          active?: boolean
          created_at?: string
          full_name?: string
          id?: string
          pin_code?: string
          role?: Database["public"]["Enums"]["app_role"]
          security_token?: string
          warehouse_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "staff_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      telegram_settings: {
        Row: {
          archive_chat_id: number | null
          archive_link_code: string
          chat_id: number | null
          cron_token: string
          id: number
          link_code: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          archive_chat_id?: number | null
          archive_link_code?: string
          chat_id?: number | null
          cron_token?: string
          id?: number
          link_code?: string
          updated_at?: string
        }
        Update: {
          archive_chat_id?: number | null
          archive_link_code?: string
          chat_id?: number | null
          cron_token?: string
          id?: number
          link_code?: string
          updated_at?: string
        }
        Relationships: []
      }
      trust_owners: {
        Row: {
          created_at: string
          id: string
          name: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          name: string
        }
        Update: {
          created_at?: string
          id?: string
          name?: string
        }
        Relationships: []
      }
      user_roles: {
        Row: {
          full_name: string | null
          id: string
          role: Database["public"]["Enums"]["app_role"]
          user_id: string
          warehouse_id: string | null
        }
        ComputedFields: never
        Insert: {
          full_name?: string | null
          id?: string
          role: Database["public"]["Enums"]["app_role"]
          user_id: string
          warehouse_id?: string | null
        }
        Update: {
          full_name?: string | null
          id?: string
          role?: Database["public"]["Enums"]["app_role"]
          user_id?: string
          warehouse_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "user_roles_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      warehouse_bots: {
        Row: {
          bot_token: string
          bot_username: string
          chat_id: number | null
          created_at: string
          id: string
          kind: string
          receives_replies: boolean
          updated_at: string
          warehouse_id: string
        }
        ComputedFields: never
        Insert: {
          bot_token: string
          bot_username?: string
          chat_id?: number | null
          created_at?: string
          id?: string
          kind: string
          receives_replies?: boolean
          updated_at?: string
          warehouse_id: string
        }
        Update: {
          bot_token?: string
          bot_username?: string
          chat_id?: number | null
          created_at?: string
          id?: string
          kind?: string
          receives_replies?: boolean
          updated_at?: string
          warehouse_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "warehouse_bots_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      warehouse_printers: {
        Row: {
          active: boolean
          address: string
          connection: string
          created_at: string
          id: string
          is_default: boolean
          model: string
          name: string
          notes: string
          paper: string
          purpose: string
          warehouse_id: string
        }
        ComputedFields: never
        Insert: {
          active?: boolean
          address?: string
          connection?: string
          created_at?: string
          id?: string
          is_default?: boolean
          model?: string
          name: string
          notes?: string
          paper?: string
          purpose?: string
          warehouse_id: string
        }
        Update: {
          active?: boolean
          address?: string
          connection?: string
          created_at?: string
          id?: string
          is_default?: boolean
          model?: string
          name?: string
          notes?: string
          paper?: string
          purpose?: string
          warehouse_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "warehouse_printers_warehouse_id_fkey"
            columns: ["warehouse_id"]
            isOneToOne: false
            referencedRelation: "warehouses"
            referencedColumns: ["id"]
          },
        ]
      }
      warehouses: {
        Row: {
          active: boolean
          created_at: string
          id: string
          invoice_address: string
          invoice_footer_note: string
          invoice_phones: string
          name: string
          services: string[]
        }
        ComputedFields: never
        Insert: {
          active?: boolean
          created_at?: string
          id?: string
          invoice_address?: string
          invoice_footer_note?: string
          invoice_phones?: string
          name: string
          services?: string[]
        }
        Update: {
          active?: boolean
          created_at?: string
          id?: string
          invoice_address?: string
          invoice_footer_note?: string
          invoice_phones?: string
          name?: string
          services?: string[]
        }
        Relationships: []
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      can_see_warehouse: { Args: { _wh: string }; Returns: boolean }
      claim_daily_report: { Args: { _day: string }; Returns: boolean }
      claim_warehouse_daily_report: {
        Args: { _day: string; _wh: string }
        Returns: boolean
      }
      commit_rolling: {
        Args: {
          p_consumed: number
          p_mode: string
          p_request: string
          p_rows: Json
          p_scrap: number
          p_scrap_notes: string
          p_source: string
        }
        Returns: Json
      }
      correct_record: {
        Args: {
          p_expected: Json
          p_id: string
          p_patch: Json
          p_reason: string
          p_table: string
        }
        Returns: Json
      }
      current_warehouse: { Args: Record<PropertyKey, never>; Returns: string }
      customer_coil_action: {
        Args: { _action: string; _data: Json }
        Returns: string
      }
      export_rolled_trust: {
        Args: { p_code: string; p_notes: string }
        Returns: Json
      }
      finance_access: {
        Args: { p_mode?: string; p_wh: string }
        Returns: boolean
      }
      finance_action: {
        Args: { p_action: string; p_data: Json }
        Returns: Json
      }
      finance_bot_action: {
        Args: { p_action: string; p_actor: string; p_data: Json }
        Returns: Json
      }
      finance_is_private: { Args: { p_id: string }; Returns: boolean }
      finance_redacted_cash: { Args: Record<PropertyKey, never>; Returns: Json }
      get_rolled_trust: { Args: { p_code: string }; Returns: Json }
      get_rolling_source: { Args: { p_qr: string }; Returns: Json }
      has_role: {
        Args: {
          _role: Database["public"]["Enums"]["app_role"]
          _user_id: string
        }
        Returns: boolean
      }
      invoice_from_exports: {
        Args: {
          p_customer: string
          p_driver?: string
          p_ids: string[]
          p_vehicle?: string
        }
        Returns: string
      }
      is_staff: { Args: { _user_id: string }; Returns: boolean }
      offline_operation_core: {
        Args: {
          p_data: Json
          p_id: string
          p_occurred: string
          p_type: string
          p_warehouse: string
        }
        Returns: Json
      }
      record_return: {
        Args: {
          p_notes?: string
          p_reason: string
          p_source: string
          p_weight: number
        }
        Returns: {
          created_at: string
          created_by: string | null
          created_by_name: string | null
          id: string
          image_url: string | null
          invoice_number: string | null
          item_count: number
          kind: Database["public"]["Enums"]["movement_kind"]
          material: string
          material_spec: string | null
          notes: string | null
          ownership: Database["public"]["Enums"]["ownership_type"]
          party_name: string | null
          qr_code: string
          return_of: string | null
          return_reason: string | null
          rolling_job_id: string | null
          source_movement_id: string | null
          stock_class: string
          verified: boolean
          verified_at: string | null
          verified_by_name: string | null
          warehouse_id: string | null
          weight: number
        }
        SetofOptions: {
          from: "*"
          to: "movements"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      resolve_offline_code: { Args: { p_code: string }; Returns: Json }
      set_invoice_verified: {
        Args: { _id: string; _verified: boolean }
        Returns: undefined
      }
      set_movement_verified: {
        Args: { _id: string; _verified: boolean }
        Returns: undefined
      }
      sync_offline_operation: {
        Args: {
          p_data: Json
          p_id: string
          p_occurred: string
          p_type: string
          p_warehouse: string
        }
        Returns: Json
      }
    }
    Enums: {
      app_role: "admin" | "keeper" | "accountant" | "manager" | "modifier"
      movement_kind: "import" | "export"
      ownership_type: "owned" | "trust"
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {
      app_role: ["admin", "keeper", "accountant", "manager", "modifier"],
      movement_kind: ["import", "export"],
      ownership_type: ["owned", "trust"],
    },
  },
} as const
