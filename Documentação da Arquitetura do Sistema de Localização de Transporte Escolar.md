# Documentação da Arquitetura do Sistema de Localização de Transporte Escolar

## 1. Introdução

Este documento detalha a arquitetura proposta para um sistema de localização de transporte escolar, composto por três aplicativos móveis distintos: um para o gerente de rota, um para o motorista e um para os alunos. O sistema visa otimizar a gestão de rotas, fornecer rastreamento em tempo real da localização dos veículos e garantir a segurança e comunicação eficiente entre todos os envolvidos. A infraestrutura será baseada em duas máquinas virtuais (VPS) e utilizará o Supabase como backend, aproveitando um domínio .com.br existente.

## 2. Requisitos do Sistema

O sistema deve atender aos seguintes requisitos:

*   **Três Aplicativos Móveis (APKs)**:
    *   **Gerente de Rota**: Gerenciamento de usuários (alunos e motoristas), criação e atribuição de rotas, povoamento inicial do banco de dados (e-mails para login).
    *   **Motorista**: Compartilhamento da localização em tempo real com os alunos de sua rota.
    *   **Aluno**: Consumo da localização em tempo real do motorista de sua rota.
*   **Backend**: Supabase para autenticação, banco de dados e funcionalidades em tempo real.
*   **Infraestrutura**: Duas VPS (uma com 4 núcleos/6GB RAM e outra com 4 núcleos/16GB RAM com Supabase já instalado).
*   **Domínio**: Utilização de um domínio .com.br existente, com necessidade de configuração de DNS e SSL.
*   **Segurança**: Implementação de medidas de segurança robustas para proteger dados e acesso.
*   **Tempo Real**: Capacidade de rastreamento e atualização de localização em tempo real.

## 3. Arquitetura Proposta

### 3.1. Visão Geral

A arquitetura proposta é dividida em camadas, garantindo modularidade, escalabilidade e segurança. O Supabase atua como o coração do backend, gerenciando dados, autenticação e comunicação em tempo real. Os aplicativos móveis interagem diretamente com o Supabase, enquanto as VPS fornecem a infraestrutura necessária para o Supabase e, potencialmente, para serviços adicionais ou APIs customizadas.

```mermaid
graph TD
    subgraph Aplicativos_Moveis [Aplicativos Móveis]
        A[App Gerente de Rota] -->|Gerencia Usuários/Rotas| B(Supabase API)
        C[App Motorista] -->|Envia Localização| B
        D[App Aluno] -->|Consome Localização| B
    end

    subgraph Infraestrutura
        B --> E[VPS 2 - 4C/16GB - Supabase]
        E --> F[PostgreSQL Database]
        E --> G[Supabase Realtime]
        E --> H[Supabase Auth]
        E --> I[Supabase Storage]
        J[VPS 1 - 4C/6GB] -->|Opcional: Backend Customizado/Proxy| B
    end

    subgraph Rede
        K[Dominio .com.br] --> L[DNS Configuration]
        L --> M[SSL/TLS]
        M --> E
        M --> J
    end
```

### 3.2. Componentes

*   **Aplicativos Móveis (Frontend)**:
    *   Desenvolvidos em Flutter ou React Native para compatibilidade multiplataforma.
    *   Interagem com o Supabase via SDKs (JavaScript para React Native, Dart para Flutter).
    *   Utilizam APIs de localização nativas dos dispositivos.
*   **Supabase (Backend as a Service - BaaS)**:
    *   **PostgreSQL Database**: Armazenamento de dados de usuários, rotas, veículos e histórico de localização.
    *   **Supabase Auth**: Gerenciamento de autenticação de usuários (e-mail/senha, OAuth).
    *   **Supabase Realtime**: Publicação e subscrição de eventos de localização em tempo real.
    *   **Supabase Storage**: Armazenamento de arquivos (ex: fotos de perfil, documentos).
    *   **Supabase Edge Functions**: Funções serverless para lógica de backend customizada (ex: validação de dados, notificações).
*   **VPS 2 (4C/16GB)**:
    *   Hospeda a instância do Supabase (já instalada).
    *   Servirá como o principal servidor de backend.
*   **VPS 1 (4C/6GB)**:
    *   Pode ser utilizada para hospedar um proxy reverso (Nginx/Caddy) para gerenciar o tráfego e SSL para o domínio principal.
    *   Pode hospedar APIs customizadas ou serviços de backend adicionais que não se encaixem diretamente nas Edge Functions do Supabase.
    *   Pode ser usada para monitoramento, logging ou backups secundários.
*   **Domínio .com.br**: Ponto de entrada para o sistema, configurado com registros DNS e certificado SSL/TLS.

### 3.3. Fluxo de Dados

1.  **Gerente de Rota**: Autentica-se no Supabase Auth. Utiliza o Supabase API para criar e gerenciar usuários (alunos, motoristas) e rotas no PostgreSQL. Os e-mails são usados para o primeiro login.
2.  **Motorista**: Autentica-se no Supabase Auth. O aplicativo coleta a localização do dispositivo (GPS) e a envia periodicamente para o PostgreSQL via Supabase API. O Supabase Realtime é utilizado para transmitir essa localização para os alunos da rota.
3.  **Aluno**: Autentica-se no Supabase Auth. O aplicativo se inscreve no canal Realtime do Supabase para receber atualizações de localização do motorista de sua rota. A localização é exibida em um mapa.

### 3.4. Tecnologias Utilizadas

*   **Frontend**: Flutter ou React Native (com SDKs do Supabase).
*   **Backend**: Supabase (PostgreSQL, Auth, Realtime, Storage, Edge Functions).
*   **Infraestrutura**: Linux (Ubuntu Server recomendado) nas VPS, Docker/Docker Compose para o Supabase self-hosted.
*   **Rede**: Nginx/Caddy (para proxy reverso e SSL), Certbot (para Let's Encrypt).

## 4. Detalhes da Implementação

### 4.1. Configuração das VPS

#### VPS 2 (4C/16GB - Supabase)

Como o Supabase já está instalado, o foco será na otimização e segurança:

1.  **Atualização do Sistema**: Manter o sistema operacional (Ubuntu) e o Docker atualizados.
    ```bash
    sudo apt update && sudo apt upgrade -y
    sudo apt autoremove -y
    ```
2.  **Configuração do Supabase**: Verificar a configuração do `docker-compose.yml` do Supabase para garantir que as portas estejam corretamente mapeadas e que o acesso externo seja controlado.
3.  **Otimização do PostgreSQL**: Ajustar parâmetros do `postgresql.conf` para a carga de trabalho esperada (ex: `shared_buffers`, `work_mem`, `max_connections`).
4.  **Monitoramento**: Implementar ferramentas de monitoramento (ex: Prometheus, Grafana) para acompanhar o desempenho do Supabase e da VPS.
5.  **Backup**: Configurar rotinas de backup automático do banco de dados PostgreSQL e dos volumes do Docker.

#### VPS 1 (4C/6GB)

Esta VPS pode atuar como um *gateway* seguro para o Supabase e/ou hospedar serviços adicionais.

1.  **Instalação de Proxy Reverso**: Instalar Nginx ou Caddy.
    ```bash
    sudo apt install nginx -y # ou caddy
    ```
2.  **Configuração do Proxy**: Configurar o Nginx/Caddy para atuar como proxy reverso, encaminhando requisições do domínio .com.br para a VPS 2 (Supabase).
    *   Exemplo de configuração Nginx (simplificado):
        ```nginx
        server {
            listen 80;
            listen [::]:80;
            server_name seu_dominio.com.br;
            return 301 https://$host$request_uri;
        }

        server {
            listen 443 ssl http2;
            listen [::]:443 ssl http2;
            server_name seu_dominio.com.br;

            ssl_certificate /etc/letsencrypt/live/seu_dominio.com.br/fullchain.pem;
            ssl_certificate_key /etc/letsencrypt/live/seu_dominio.com.br/privkey.pem;

            location / {
                proxy_pass http://IP_DA_VPS_2:PORTA_SUPABASE;
                proxy_set_header Host $host;
                proxy_set_header X-Real-IP $remote_addr;
                proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
                proxy_set_header X-Forwarded-Proto $scheme;
            }
        }
        ```

### 4.2. Configuração do Domínio e SSL

1.  **Registros DNS**: No painel do seu registrador de domínio (.com.br), configure os seguintes registros:
    *   Um registro `A` apontando `seu_dominio.com.br` para o IP público da **VPS 1**.
    *   Um registro `A` apontando `www.seu_dominio.com.br` para o IP público da **VPS 1**.
    *   (Opcional) Um registro `A` para um subdomínio (ex: `api.seu_dominio.com.br`) se a VPS 2 for acessada diretamente ou via proxy.
2.  **Certificado SSL/TLS**: Utilize o Certbot com Let's Encrypt na **VPS 1** para gerar e instalar certificados SSL gratuitos. Isso garantirá que toda a comunicação entre os aplicativos e o backend seja criptografada (HTTPS).
    ```bash
    sudo snap install core; sudo snap refresh core
    sudo snap install --classic certbot
    sudo ln -s /snap/bin/certbot /usr/bin/certbot
    sudo certbot --nginx -d seu_dominio.com.br -d www.seu_dominio.com.br
    ```
    O Certbot configurará automaticamente o Nginx para usar o SSL e renovará os certificados.

### 4.3. Segurança

*   **Row-Level Security (RLS) no Supabase**: Essencial para garantir que cada usuário (aluno, motorista, gerente) só possa acessar e manipular os dados aos quais tem permissão. Por exemplo, um aluno só pode ver a localização do motorista de sua rota, e um motorista só pode atualizar sua própria localização.
    *   Exemplo de política RLS para tabela `locations`:
        ```sql
        -- Habilitar RLS na tabela
        ALTER TABLE locations ENABLE ROW LEVEL SECURITY;

        -- Política para motoristas: podem inserir e atualizar sua própria localização
        CREATE POLICY 
driver_can_update_own_location ON locations
            FOR UPDATE
            TO authenticated
            USING (auth.uid() = driver_id)
            WITH CHECK (auth.uid() = driver_id);

        CREATE POLICY driver_can_insert_own_location ON locations
            FOR INSERT
            TO authenticated
            WITH CHECK (auth.uid() = driver_id);

        -- Política para alunos: podem selecionar a localização dos motoristas de sua rota
        CREATE POLICY student_can_view_driver_location ON locations
            FOR SELECT
            TO authenticated
            USING (driver_id IN (SELECT driver_id FROM student_routes WHERE student_id = auth.uid()));

        -- Política para gerentes: podem ver e gerenciar todas as localizações (requer role específica)
        CREATE POLICY manager_full_access_locations ON locations
            FOR ALL
            TO authenticated
            USING (auth.role() = 'manager');
        ```
    *   **Importante**: Definir as `driver_id` e `student_id` nas tabelas de usuários e rotas para que correspondam ao `auth.uid()` do Supabase.
*   **Autenticação Segura**: Utilizar as funcionalidades de autenticação do Supabase, incluindo JWTs (JSON Web Tokens) para sessões seguras e renovação de tokens.
*   **API Keys e Segredos**: Nunca expor chaves de API ou segredos diretamente no código dos aplicativos móveis. Utilizar variáveis de ambiente ou serviços de gerenciamento de segredos.
*   **Firewall (UFW)**: Configurar firewalls nas duas VPS para permitir apenas o tráfego essencial (SSH, HTTP/HTTPS, portas do Supabase).
    ```bash
    sudo ufw enable
    sudo ufw allow ssh
    sudo ufw allow http
    sudo ufw allow https
    sudo ufw allow 5432/tcp # Porta PostgreSQL (se acessível externamente, com cautela)
    sudo ufw allow 8000/tcp # Porta Supabase Realtime (exemplo)
    ```
*   **Atualizações de Segurança**: Manter o sistema operacional, Docker e todas as dependências atualizadas para proteger contra vulnerabilidades conhecidas.
*   **Monitoramento de Logs**: Monitorar logs de acesso e de erro para identificar atividades suspeitas ou falhas de segurança.

### 4.4. Considerações de Performance e Escalabilidade

*   **Realtime do Supabase**: O serviço Realtime do Supabase é otimizado para lidar com um grande número de conexões e atualizações de dados em tempo real. No entanto, é crucial otimizar a frequência de envio de localização pelos motoristas para evitar sobrecarga.
*   **Otimização de Consultas PostgreSQL**: Utilizar índices apropriados nas tabelas (especialmente em `driver_id`, `student_id`, `route_id` e colunas de tempo) para acelerar as consultas.
*   **Edge Functions**: Para lógica de backend mais complexa ou que exija baixa latência, as Edge Functions do Supabase (baseadas em Deno) podem ser utilizadas para processamento próximo ao usuário.
*   **Cache**: Implementar cache para dados estáticos ou pouco alterados para reduzir a carga no banco de dados.

## 5. Próximos Passos e Recomendações

1.  **Configuração DNS**: Configure os registros `A` para a VPS 1 no seu registrador de domínio.
2.  **Instalação de Proxy e SSL**: Na VPS 1, instale Nginx/Caddy e configure o SSL com Certbot.
3.  **Configuração do Supabase**: Revise a configuração do Supabase na VPS 2, garantindo que esteja acessível via proxy e que as portas estejam seguras.
4.  **Desenvolvimento dos Aplicativos**: Inicie o desenvolvimento dos três aplicativos, focando na integração com o Supabase Auth, Database e Realtime.
5.  **Implementação de RLS**: Defina e teste rigorosamente as políticas de Row-Level Security no Supabase para todas as tabelas sensíveis.
6.  **Testes de Carga**: Realize testes de carga para simular múltiplos motoristas enviando localização e múltiplos alunos consumindo, a fim de identificar gargalos e otimizar o sistema.
7.  **Monitoramento Contínuo**: Implemente um sistema de monitoramento para acompanhar a saúde e o desempenho da infraestrutura e do Supabase.

## 6. Referências

[1] Building Real-Time Location Apps with Flutter and Supabase - https://www.francescatabor.com/articles/2025/12/29/building-real-time-location-apps-with-flutter-and-supabase-a-practical-methodology
[2] Realtime | Supabase Docs - https://supabase.com/docs/guides/realtime
[3] Advanced Location Tracking in Flutter: The Complete 2026 Guide - https://medium.com/@ali.mohamed.hgr/advanced-location-tracking-in-flutter-the-complete-2026-guide-cce138f2d558
[4] Real-Time Location Tracking & Live Route Updates in React Native - https://dev.to/dainyjose/real-time-location-tracking-live-route-updates-in-react-native-4g15
[5] Build Real-Time Location Tracking in FlutterFlow with Supabase and Google Maps - https://blupry.io/blog/build-real-time-location-tracking-in-flutterflow-with-supabase-and-google-maps/
[6] Supabase location updates from a react-native mobile app - https://www.reddit.com/r/Supabase/comments/1imac7f/supabase_location_updates_from_a_reactnative/
[7] My currently best security practices when working with Supabase - https://www.reddit.com/r/Supabase/comments/1lsaefb/my_currently_best_security_practices_when_working/
[8] Best Practices for Supabase | Security, Scaling & Performance - https://www.leanware.co/insights/supabase-best-practices
[9] Best Practices for Securing and Scaling Supabase for Production Data Workloads - https://medium.com/@firmanbrilian/best-practices-for-securing-and-scaling-supabase-for-production-data-workloads-4394aba9e868
[10] Best Practices or Patterns for implementing Realtime Location Tracking - https://github.com/orgs/supabase/discussions/21995
[11] How Supabase Builds Fast and Stays Secure - https://www.aikido.dev/blog/supabase-approach-to-secure-by-default-development
[12] Self host Supabase on your own VPS step by step - https://www.youtube.com/watch?v=Q0cudJ5YFJ4
[13] Self-Hosting | Supabase Docs - https://supabase.com/docs/guides/self-hosting
[14] How to add SSL to Supabase server? - https://www.reddit.com/r/Supabase/comments/1mmnmn5/how_to_add_ssl_to_supabase_server/
[15] The ultimate Supabase self-hosting Guide - David Lorenz - https://activeno.de/blog/2023-08/the-ultimate-supabase-self-hosting-guide/
