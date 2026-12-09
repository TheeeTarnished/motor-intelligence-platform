import { Injectable, Logger, ServiceUnavailableException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Transporter, createTransport } from 'nodemailer';

export interface CodeMail {
  to: string;
  name: string;
  code: string;
  purpose: 'sign_in' | 'reset_password';
  validMinutes: number;
}

/**
 * Sends one-time codes over SMTP (Gmail App Password, Resend SMTP, ...), configured by SMTP_* in .env.
 * Without SMTP outside production the code is written to the server log so the flow stays testable;
 * in production a missing SMTP configuration is an error, never a silent bypass.
 */
@Injectable()
export class MailService {
  private readonly logger = new Logger('MailService');
  private readonly transporter: Transporter | null;
  private readonly from: string;
  private readonly production: boolean;

  constructor(config: ConfigService) {
    const host = config.get<string>('SMTP_HOST');
    const port = Number(config.get<string>('SMTP_PORT') || 465);
    const user = config.get<string>('SMTP_USER');
    this.production = config.get<string>('NODE_ENV') === 'production';
    this.from = config.get<string>('SMTP_FROM') || user || '';
    this.transporter = host
      ? createTransport({
        host,
        port,
        secure: port === 465,
        auth: user ? { user, pass: config.get<string>('SMTP_PASS') } : undefined,
      })
      : null;
  }

  async sendCode(mail: CodeMail): Promise<void> {
    const subject = mail.purpose === 'reset_password'
      ? `Kode atur ulang kata sandi: ${mail.code}`
      : `Kode masuk Motor Intelligence: ${mail.code}`;
    const action = mail.purpose === 'reset_password' ? 'mengatur ulang kata sandi' : 'masuk ke aplikasi';
    const text = [
      `Halo ${mail.name},`,
      '',
      `Kode untuk ${action} Motor Intelligence:`,
      '',
      `    ${mail.code}`,
      '',
      `Kode berlaku ${mail.validMinutes} menit dan hanya bisa dipakai sekali.`,
      'Jangan berikan kode ini kepada siapa pun. Abaikan email ini jika Anda tidak memintanya.',
    ].join('\n');

    if (!this.transporter) {
      if (this.production) {
        throw new ServiceUnavailableException({ code: 'EMAIL_NOT_CONFIGURED', message: 'Layanan email belum diatur' });
      }
      this.logger.warn(`SMTP belum diatur. Kode ${mail.purpose} untuk ${mail.to}: ${mail.code}`);
      return;
    }
    try {
      await this.transporter.sendMail({ from: this.from, to: mail.to, subject, text });
    } catch (error) {
      this.logger.error(`Gagal mengirim email ke ${mail.to}: ${(error as Error).message}`);
      throw new ServiceUnavailableException({ code: 'EMAIL_SEND_FAILED', message: 'Email kode belum bisa dikirim. Coba lagi sebentar.' });
    }
  }
}
