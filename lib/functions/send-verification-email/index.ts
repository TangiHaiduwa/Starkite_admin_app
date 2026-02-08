// supabase/functions/send-verification-notification/index.ts
import { serve } from 'https://deno.land/std@0.168.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const { provider_id, provider_email, provider_name, status, notes, date } = await req.json();

    if (!provider_id) {
      throw new Error('Provider ID is required');
    }

    const supabaseClient = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
    );

    // 1. Create app notification in database
    const { error: notifError } = await supabaseClient
      .from('notifications')
      .insert({
        user_id: provider_id,
        title: status === 'verified' ? '🎉 Application Approved!' : 'Application Update',
        message: status === 'verified'
          ? 'Your provider application has been approved. You can now start accepting jobs.'
          : 'Your application status has been updated.',
        type: 'verification',
        is_read: false,
        created_at: new Date().toISOString(),
      });

    if (notifError) {
      console.error('Error creating notification:', notifError);
    }

    // 2. Send email using Supabase's email service
    if (provider_email) {
      await sendSupabaseEmail(supabaseClient, provider_email, provider_name, status, notes, date);
    }

    return new Response(
      JSON.stringify({
        success: true,
        message: 'Notifications sent successfully',
      }),
      {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        status: 200,
      },
    );
  } catch (error) {
    console.error('Error:', error);

    return new Response(
      JSON.stringify({
        success: false,
        error: error.message
      }),
      {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        status: 500,
      },
    );
  }
});

async function sendSupabaseEmail(
  supabaseClient: any,
  email: string,
  name: string,
  status: string,
  notes: string,
  date: string
) {
  try {
    // Method 1: Use Supabase's built-in email (if configured)
    const subject = status === 'verified'
      ? '🎉 Your Starkite Application Has Been Approved!'
      : 'Starkite Application Status Update';

    const htmlContent = generateEmailHTML(name, status, notes, date);
    const textContent = generateEmailText(name, status, notes, date);

    // Insert into emails table (Supabase will send it)
    const { error: emailError } = await supabaseClient
      .from('emails')
      .insert({
        to_email: email,
        subject: subject,
        html_content: htmlContent,
        text_content: textContent,
        status: 'pending',
        created_at: new Date().toISOString(),
      });

    if (emailError) {
      console.error('Error queueing email:', emailError);
    } else {
      console.log('Email queued for:', email);
    }

  } catch (err) {
    console.error('Email sending error:', err);
  }
}

function generateEmailHTML(name: string, status: string, notes: string, date: string): string {
  const isVerified = status === 'verified';

  return `
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <style>
        body { font-family: Arial, sans-serif; line-height: 1.6; color: #333; max-width: 600px; margin: 0 auto; padding: 20px; }
        .header { background: #0A5C36; color: white; padding: 20px; text-align: center; }
        .content { background: #f9f9f9; padding: 30px; }
        .status { display: inline-block; padding: 8px 16px; border-radius: 20px; font-weight: bold; margin: 10px 0; }
        .verified { background: #d4edda; color: #155724; }
        .rejected { background: #f8d7da; color: #721c24; }
        .footer { margin-top: 30px; padding-top: 20px; border-top: 1px solid #ddd; color: #666; font-size: 14px; }
      </style>
    </head>
    <body>
      <div class="header">
        <h2>Starkite</h2>
      </div>

      <div class="content">
        <h3>Hello ${name},</h3>

        <div class="status ${isVerified ? 'verified' : 'rejected'}">
          ${isVerified ? '✅ APPLICATION APPROVED' : '⚠️ APPLICATION UPDATE'}
        </div>

        <p>
          ${isVerified
            ? 'Your provider application has been <strong>approved</strong>.'
            : 'Your application status has been updated.'
          }
        </p>

        ${notes ? `<p><strong>Notes:</strong> ${notes}</p>` : ''}

        <p>Please check your Starkite app for more details.</p>

        <div class="footer">
          <p>Date: ${date}</p>
          <p>© Starkite ${new Date().getFullYear()}</p>
        </div>
      </div>
    </body>
    </html>
  `;
}

function generateEmailText(name: string, status: string, notes: string, date: string): string {
  const isVerified = status === 'verified';

  return `
Hello ${name},

${isVerified
  ? '✅ Your Starkite application has been APPROVED!'
  : 'Your Starkite application status has been updated.'
}

${notes ? `Notes: ${notes}` : ''}

Date: ${date}

© Starkite ${new Date().getFullYear()}
  `;
}