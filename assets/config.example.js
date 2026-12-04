// MODELO: copie este arquivo para assets/config.js e preencha.
// Preencha com os dados do projeto cantina_dom_bosco no Supabase:
// Project Settings > API (ou "API Keys"): Project URL e a chave pública (publishable/anon).
// A chave pública pode ficar no código; NUNCA coloque aqui a chave secreta (service_role/secret).
window.CANTINA_CONFIG = {
  SUPABASE_URL: 'https://SEU-PROJETO.supabase.co',
  SUPABASE_KEY: 'SUA-CHAVE-PUBLICA',
  // Família de teste mostrada no app (coluna "familia" da tabela alunos).
  FAMILIA: 'demo',
  // Intervalo de atualização das telas, em milissegundos.
  INTERVALO_MS: 3000,
  // Largura do papel da impressora do PDV, em milímetros (58 ou 80).
  CUPOM_LARGURA_MM: 58,
  // Chave Pix mostrada no QR Code SIMULADO (ainda não realiza pagamento).
  PIX_CHAVE: 'chave-pix-simulada'
};
