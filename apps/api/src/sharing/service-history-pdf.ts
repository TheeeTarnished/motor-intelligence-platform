import PDFDocument from 'pdfkit';
import { publicServiceHistory } from './sharing.service';

type ServiceHistory = ReturnType<typeof publicServiceHistory>;

const TYPE_LABELS: Record<string, string> = { maintenance: 'Perawatan', replacement: 'Penggantian', inspection: 'Pemeriksaan' };

function formatDate(value: Date | string) {
  const date = new Date(value);
  return `${String(date.getUTCDate()).padStart(2, '0')}/${String(date.getUTCMonth() + 1).padStart(2, '0')}/${date.getUTCFullYear()}`;
}

function formatKm(value: number | null) {
  return value == null ? '-' : `${value.toLocaleString('id-ID')} km`;
}

/** Renders the same personal-data-free history that the share link exposes. */
export function renderServiceHistoryPdf(history: ServiceHistory): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    const doc = new PDFDocument({ size: 'A4', margin: 50, info: { Title: 'Riwayat Servis Motor', Producer: 'Motor Intelligence Platform' } });
    const chunks: Buffer[] = [];
    doc.on('data', (chunk: Buffer) => chunks.push(chunk));
    doc.on('end', () => resolve(Buffer.concat(chunks)));
    doc.on('error', reject);

    const m = history.motorcycle;
    doc.fontSize(18).font('Helvetica-Bold').text('Riwayat Servis Motor');
    doc.moveDown(0.5).fontSize(12).font('Helvetica')
      .text(`${m.brand} ${m.model}${m.variant ? ` ${m.variant}` : ''} (${m.productionYear})`)
      .text(`Kategori: ${m.category ?? '-'}`)
      .text(`Odometer terakhir: ${formatKm(m.currentOdometer)}`);
    doc.moveDown(0.3).fontSize(9).fillColor('#555555')
      .text(`Dibuat: ${formatDate(history.generatedAt)}${history.expiresAt ? ` - tautan berlaku sampai ${formatDate(history.expiresAt)}` : ''}`)
      .text('Data dicatat oleh pemilik. Dokumen ini tidak memuat identitas pemilik, plat nomor, catatan pribadi, atau biaya.');
    doc.fillColor('#000000').moveDown(1);

    if (!history.records.length) {
      doc.fontSize(11).text('Belum ada catatan servis.');
    }
    for (const record of history.records) {
      if (doc.y > doc.page.height - 120) doc.addPage();
      doc.fontSize(11).font('Helvetica-Bold')
        .text(`${formatDate(record.performedAt)}  |  ${TYPE_LABELS[record.type] ?? record.type}  |  ${formatKm(record.odometerValue)}`);
      doc.font('Helvetica').fontSize(10);
      if (record.workshopName) doc.text(`Bengkel: ${record.workshopName}`);
      for (const item of record.items) doc.text(`- ${item.itemName}: ${item.action}`, { indent: 10 });
      doc.moveDown(0.6);
    }
    doc.end();
  });
}
