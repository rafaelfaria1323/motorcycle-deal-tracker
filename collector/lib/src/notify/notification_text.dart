/// Persisted account-language codes, shared with the app and database.
enum NotificationLanguage {
  portuguese('pt'),
  english('en');

  const NotificationLanguage(this.code);

  final String code;

  static NotificationLanguage fromCode(String code) => switch (code) {
    'pt' => portuguese,
    'en' => english,
    _ => throw FormatException('Unsupported notification language: $code'),
  };
}

/// Bundled notification copy. Seller content and diagnostics never pass here.
extension NotificationText on NotificationLanguage {
  String _text(String portuguese, String english) => switch (this) {
    .portuguese => portuguese,
    .english => english,
  };

  String alertHeading(String type, {required bool myColour}) => switch (type) {
    'new_listing' when myColour => _text(
      '🆕 Novo anúncio na sua cor',
      '🆕 New listing in your colour',
    ),
    'new_listing' => _text('🆕 Novo anúncio', '🆕 New listing'),
    'price_reduction' => _text('📉 Baixa de preço', '📉 Price drop'),
    'price_increase' => _text('📈 Subida de preço', '📈 Price rise'),
    'excellent_opportunity' => _text(
      '🔥 Excelente oportunidade',
      '🔥 Excellent opportunity',
    ),
    'listing_removed' => _text('🚫 Anúncio removido', '🚫 Listing removed'),
    'back_on_market' => _text('🔁 Voltou ao mercado', '🔁 Back on the market'),
    'target_price_reached' => _text(
      '🎯 Chegou ao seu preço',
      '🎯 Your target price was reached',
    ),
    _ => _text('🔔 Alerta', '🔔 Alert'),
  };

  String previously(String price) => _text('antes $price', 'previously $price');
  String targetPrice(String price) =>
      _text('o seu preço: $price', 'your target: $price');
  String get inYourColour => _text('Na sua cor', 'In your colour');
  String score(int? value) => _text('Pontuação $value', 'Score $value');

  String get testTitle => _text('Notificação de teste', 'Test notification');
  String get testBody => _text(
    'As notificações chegam a este aparelho. Os alertas aparecem assim '
        'depois de cada recolha.',
    'This device receives notifications. Alerts appear like this '
        'after each collection.',
  );
  String get testNote => _text(
    'Exemplo de teste: nada mudou.',
    'Test example: nothing has changed.',
  );
  String get example => _text('exemplo', 'example');

  String get recovered => _text(
    '✅ A recolha de anúncios voltou a funcionar.',
    '✅ Listing collection is working again.',
  );
  String get blocked => _text(
    '⛔ Um site recusou os pedidos da recolha de anúncios.',
    '⛔ A site refused the listing collector\'s requests.',
  );
  String get blockedAdvice => _text(
    'A recolha desse site fica em pausa durante 24 h e volta a tentar '
        'automaticamente.',
    'Collection from that site is paused for 24 hours and will resume '
        'automatically.',
  );
  String get failed => _text(
    '⚠️ A recolha de anúncios falhou.',
    '⚠️ Listing collection failed.',
  );
  String get failedTwice => _text(
    '⚠️ A recolha de anúncios falhou duas vezes seguidas.',
    '⚠️ Listing collection failed twice in a row.',
  );
  String get notStarted => _text(
    'Parou antes de começar (ao preparar a execução no GitHub): nada foi '
        'recolhido. Veja a execução em Estado da recolha.',
    'It stopped before starting (while preparing the GitHub run): nothing '
        'was collected. See the run in Collection status.',
  );
  String get failedAdvice => _text(
    'Os preços na app podem ficar desatualizados até a recolha voltar a '
        'funcionar.',
    'Prices in the app may be out of date until collection is working again.',
  );

  (String, String) collectionStopped(String hours, String lastRun) => (
    _text(
      '⚠️ Nenhuma recolha de anúncios começou nas últimas $hours h',
      '⚠️ No listing collection has started in the last $hours h',
    ),
    _text(
      'A última foi a $lastRun. O token do GitHub no Supabase pode ter '
          'expirado ou o agendamento parou: veja "Scheduled runs" em '
          'docs/hosting.md.',
      'The last one was on $lastRun. The GitHub token in Supabase may have '
          'expired or the schedule stopped: see "Scheduled runs" in '
          'docs/hosting.md.',
    ),
  );
  (String, String) get collectionResumed => (
    _text(
      '✅ As recolhas de anúncios voltaram a começar.',
      '✅ Listing collections are starting again.',
    ),
    _text(
      'O agendamento voltou a iniciá-las.',
      'The schedule is starting them again.',
    ),
  );
  (String, String) githubTokenRefused(String status) => (
    _text(
      '🔑 O GitHub recusou o token que inicia as recolhas (HTTP $status)',
      '🔑 GitHub refused the token that starts the collections (HTTP $status)',
    ),
    _text(
      'Sem ele as recolhas não começam: crie um novo e substitua-o no Vault '
          'do Supabase (docs/hosting.md).',
      'Without it no collection starts: create a new one and replace it in '
          "Supabase's Vault (docs/hosting.md).",
    ),
  );
  (String, String) githubTokenExpiring(String date) => (
    _text(
      '🔑 O token do GitHub que inicia as recolhas expira a $date',
      '🔑 The GitHub token that starts the collections expires on $date',
    ),
    _text(
      'Crie um novo e substitua-o no Vault do Supabase (docs/hosting.md).',
      "Create a new one and replace it in Supabase's Vault (docs/hosting.md).",
    ),
  );
  (String, String) listingsPruned(String deleted, String megabytes) => (
    _text(
      '🧹 Foram apagados $deleted anúncios antigos',
      '🧹 $deleted old listings were deleted',
    ),
    _text(
      'A base de dados chegou a $megabytes MB (limite gratuito: 500 MB): '
          'eram de modelos que ninguém acompanha.',
      'The database reached $megabytes MB (free limit: 500 MB): they were of '
          'models nobody follows.',
    ),
  );
  (String, String) databaseGrowing(
    String megabytes,
    String perWeek,
    String limit,
    String days,
  ) => (
    _text(
      '🗄️ A base de dados chega aos $limit MB em cerca de $days dias',
      '🗄️ The database reaches $limit MB in about $days days',
    ),
    _text(
      'Tem $megabytes MB e cresce $perWeek MB por semana. Aos 400 MB '
          'apagam-se os anúncios antigos de modelos que ninguém acompanha; o '
          'plano gratuito acaba nos 500 MB. Veja as maiores tabelas em '
          'Estado da recolha.',
      'It holds $megabytes MB and grows $perWeek MB a week. At 400 MB the '
          "old listings of models nobody follows are deleted; the free plan "
          'ends at 500 MB. See the biggest tables in Collection status.',
    ),
  );
  (String, String) taxTablesChanged(String year, List<String> differences) => (
    _text(
      '🧾 As tabelas do ISV e do IUC de $year não batem com a app',
      "🧾 The $year ISV and IUC tables don't match the app",
    ),
    [
      ...differences,
      _text(
        'Atualize isvBands, iucBands e motorcycle_isv (tool/tax_tables.py).',
        'Update isvBands, iucBands and motorcycle_isv (tool/tax_tables.py).',
      ),
    ].join('\n'),
  );

  /// The weekly score check's findings (N.232): what to look at, then
  /// where the report is.
  (String, String) scoreCheckFound({
    required List<(String, int)> estimates,
    required int bands,
    required int fast,
    required int seenOnce,
  }) {
    final total = estimates.length + bands + fast + seenOnce;
    return (
      _text(
        '📊 A verificação das pontuações tem '
            '${_count(total, 'ponto', 'pontos')} a ver',
        '📊 The score check found '
            '${_count(total, 'thing', 'things')} to look at',
      ),
      [
        for (final (model, position) in estimates)
          position < 0
              ? _text(
                  '$model: as vendas prováveis pediam ${-position} % acima '
                      'da estimativa',
                  '$model: likely sales asked ${-position} % above the '
                      'estimate',
                )
              : _text(
                  '$model: as vendas prováveis pediam $position % abaixo '
                      'da estimativa',
                  '$model: likely sales asked $position % below the '
                      'estimate',
                ),
        if (bands > 0)
          _text(
            'Deal Score: ${_count(bands, 'faixa vende', 'faixas vendem')} '
                'menos do que a de baixo',
            'Deal Score: ${_count(bands, 'band sells', 'bands sell')} less '
                'than the one below',
          ),
        if (fast > 0)
          _text(
            'Os bons negócios saem no próprio dia: a recolha encontra-os tarde',
            'Good deals go within a day: the collection finds them late',
          ),
        if (seenOnce > 0)
          _text(
            'Bons negócios vistos por uma só recolha: saem antes da seguinte',
            'Good deals seen by one run only: they go before the next',
          ),
        _text(
          'O relatório está no resumo do Score check, no GitHub.',
          "The report is in the Score check run's summary on GitHub.",
        ),
      ].join('\n'),
    );
  }

  /// The weekly spelling check's findings (N.232): the words, the rule
  /// word each is near and their ads, then what to do.
  (String, String) spellingCheckFound(
    int count,
    List<(String, String, int)> words,
  ) => (
    _text(
      '✏️ ${_count(count, 'palavra mal escrita', 'palavras mal escritas')} '
          'nas regras',
      '✏️ ${_count(count, 'misspelt rule word', 'misspelt rule words')}',
    ),
    [
      for (final (word, correction, ads) in words)
        _text(
          '«$word» por «$correction»: ${_count(ads, 'anúncio', 'anúncios')}',
          '“$word” for “$correction”: ${_count(ads, 'listing', 'listings')}',
        ),
      if (count > words.length)
        _text(
          'E mais ${count - words.length}.',
          'And ${count - words.length} more.',
        ),
      _text(
        'Junte a grafia à regra; o relatório está no resumo do Spelling '
            'check, no GitHub.',
        "Add the spelling to the rule; the report is in the Spelling check "
            "run's summary on GitHub.",
      ),
    ].join('\n'),
  );

  /// The app's new kinds of error of the day (N.234): how many, how often,
  /// the most frequent one's message, and where to see them.
  (String, String) appErrorsFound(int errors, int times, String? message) => (
    _text(
      '🐞 ${_count(errors, 'erro novo', 'erros novos')} na app',
      '🐞 ${_count(errors, 'new error', 'new errors')} in the app',
    ),
    [
      _text(
        'Aconteceram ${_count(times, 'vez', 'vezes')}.',
        'They happened ${_count(times, 'time', 'times')}.',
      ),
      ?message,
      _text(
        'Veja-os em Estado da recolha, em Erros da app.',
        'See them in Collection status, under App errors.',
      ),
    ].join('\n'),
  );

  String _count(int count, String one, String many) =>
      '$count ${count == 1 ? one : many}';
  String newListings(int count) => _text(
    _count(count, 'anúncio novo', 'anúncios novos'),
    _count(count, 'new listing', 'new listings'),
  );
  String priceDrops(int count) => _text(
    _count(count, 'baixa de preço', 'baixas de preço'),
    _count(count, 'price drop', 'price drops'),
  );
  String goneListings(int count) => _text(
    _count(count, 'saiu do mercado', 'saíram do mercado'),
    '$count left the market',
  );

  /// The title of a run's summary of [count] more alerts.
  String moreAlerts(int count) => _text(
    '🔔 Mais ${_count(count, 'alerta', 'alertas')}',
    '🔔 ${_count(count, 'more alert', 'more alerts')}',
  );

  /// "[count] alerts of [type]", one part of that summary.
  String alertCount(String type, int count) => switch (type) {
    'new_listing' => newListings(count),
    'price_reduction' => priceDrops(count),
    'price_increase' => _text(
      _count(count, 'subida de preço', 'subidas de preço'),
      _count(count, 'price rise', 'price rises'),
    ),
    'excellent_opportunity' => _text(
      _count(count, 'excelente oportunidade', 'excelentes oportunidades'),
      _count(count, 'excellent opportunity', 'excellent opportunities'),
    ),
    'listing_removed' => _text(
      _count(count, 'anúncio removido', 'anúncios removidos'),
      _count(count, 'listing removed', 'listings removed'),
    ),
    'back_on_market' => _text(
      _count(count, 'voltou ao mercado', 'voltaram ao mercado'),
      '$count back on the market',
    ),
    'target_price_reached' => _text(
      _count(count, 'chegou ao seu preço', 'chegaram ao seu preço'),
      '$count at your target price',
    ),
    _ => _text(
      _count(count, 'alerta', 'alertas'),
      _count(count, 'alert', 'alerts'),
    ),
  };

  String weekTitle(String from, String to) => _text(
    '📊 Resumo da semana · $from a $to',
    '📊 Weekly summary · $from to $to',
  );
  String bestDeal(String deal) => _text('Melhor: $deal', 'Best: $deal');

  String get bikeValueTitle => _text(
    '💶 Já sabemos quanto vale a sua mota',
    '💶 Your bike\'s value is ready',
  );
  String bikeValueEstimate(String price, int count) => _text(
    'Cerca de $price (de ${_count(count, 'anúncio', 'anúncios')})',
    'About $price (from ${_count(count, 'listing', 'listings')})',
  );
  String get bikeValueNone => _text(
    'Ainda não há anúncios suficientes para uma estimativa.',
    'There aren\'t enough listings for an estimate yet.',
  );

  String get adCheckTitle =>
      _text('🔎 O anúncio já foi avaliado', '🔎 The ad has been evaluated');
  String adCheckDealScore(int score) =>
      _text('Deal Score $score/100', 'Deal Score $score/100');
  String adCheckRiskScore(int score) =>
      _text('Risco $score/100', 'Risk $score/100');
  String get adCheckNoScore => _text(
    'Ainda sem pontuação: veja o anúncio na app.',
    'No score yet: see the ad in the app.',
  );
  String get adCheckNotFoundTitle =>
      _text('🔎 Não encontrámos o anúncio', '🔎 We couldn\'t find the ad');
  String get adCheckNotFound => _text(
    'As pesquisas do modelo não o mostraram (saiu, ou é de outro modelo ou ano).',
    'The model\'s searches didn\'t show it (gone, or another model or year).',
  );

  String get photoExamTitle => _text(
    '📷 Todas as fotos foram examinadas',
    '📷 Every photo was examined',
  );
  String photoExamHints(int kinds) => kinds == 0
      ? _text(
          'Nenhuma pista de problemas nas fotos.',
          'No hint of problems in the photos.',
        )
      : _text(
          '${_count(kinds, 'pista', 'pistas')} nas fotos: veja a Avaliação.',
          '${_count(kinds, 'hint', 'hints')} in the photos: see the Assessment.',
        );

  String visitTitle(int day, String time) => switch (day) {
    0 => _text('📍 Visita hoje às $time', '📍 Viewing today at $time'),
    1 => _text('📍 Visita amanhã às $time', '📍 Viewing tomorrow at $time'),
    _ => _text(
      '📍 Visita daqui a $day dias, às $time',
      '📍 Viewing in $day days, at $time',
    ),
  };
  String get visitBring => _text(
    'Leve a lista «Para a visita»: está no anúncio.',
    'Take the viewing checklist with you: it\'s on the listing.',
  );
  String get visitAdGone => _text(
    'O anúncio já saiu: confirme com o vendedor antes de ir.',
    'The listing is gone: check with the seller before you go.',
  );

  String boughtTitle(String bike) =>
      _text('🔑 Comprou a $bike?', '🔑 Did you buy the $bike?');
  String get boughtBody => _text(
    'O anúncio saiu depois da sua visita. Se a comprou, guarde-a em '
        '«A minha mota»: fica com o valor e a manutenção.',
    'The listing came down after your viewing. If you bought it, keep it '
        'in My bike for its value and servicing.',
  );

  String recallTitle(String bike) =>
      _text('⚠️ Recolha na UE: $bike', '⚠️ EU recall: $bike');
  String recallCode(String code) =>
      _text('Código da marca: $code.', 'Maker\'s code: $code.');
  String get recallAskDealer => _text(
    'Peça a um concessionário da marca que verifique pelo número de quadro.',
    'Ask a dealer of the brand to check it by the frame number.',
  );
  String get recallAskSeller => _text(
    'Pergunte ao vendedor se a recolha já foi feita.',
    'Ask the seller whether the recall work was done.',
  );

  /// The app's names of the maintenance jobs ("Revisão", N.177).
  String jobName(String job) => switch (job) {
    'service' => _text('Revisão', 'Service'),
    'valve_check' => _text('Afinação de válvulas', 'Valve check'),
    'brake_fluid' => _text('Líquido dos travões', 'Brake fluid'),
    'tyres' => _text('Pneus', 'Tyres'),
    'chain' => _text('Kit de transmissão', 'Chain and sprockets'),
    _ => job,
  };
  String maintenanceTitle(String bike) => _text(
    '🔧 A sua $bike: manutenção a marcar',
    '🔧 Your $bike: maintenance to book',
  );
  String get maintenanceDueNow => _text('já', 'due now');

  /// "faltam 400 km ou 17 dias" / "400 km or 17 days to go".
  String maintenanceLeft({String? km, int? days}) {
    final dayText = days == null
        ? null
        : _text(
            days == 1 ? '1 dia' : '$days dias',
            days == 1 ? '1 day' : '$days days',
          );
    final parts = [?km, ?dayText].join(_text(' ou ', ' or '));
    final many = km != null || (days ?? 0) != 1;
    return _text(many ? 'faltam $parts' : 'falta $parts', '$parts to go');
  }

  String maintenanceToBook(String bikes) =>
      _text('🔧 A marcar: $bikes', '🔧 To book: $bikes');
  String registrationTitle(String bike) => _text(
    '📋 Registo da sua $bike em seu nome',
    '📋 Registering your $bike in your name',
  );
  String registrationSoon(int days, String deadline) => _text(
    '${days == 1 ? 'Falta 1 dia' : 'Faltam $days dias'} para o prazo '
        '($deadline): peça o registo online ou num balcão do Registo '
        'Automóvel e marque-o em "Depois da compra".',
    '${days == 1 ? '1 day' : '$days days'} to the deadline ($deadline): '
        'ask for it online or at a Registo Automóvel desk and tick it in '
        '"After buying".',
  );
  String registrationDue(String deadline) => _text(
    'O prazo é $deadline: se ainda não o pediu, peça-o já (depois há '
        'coima) e marque-o em "Depois da compra".',
    'The deadline is $deadline: if you haven\'t asked for it yet, do it now '
        '(after it there\'s a fine) and tick it in "After buying".',
  );

  String ownedBikeValueTitle(String bike, String price) => _text(
    '💶 A sua $bike vale cerca de $price',
    '💶 Your $bike is worth about $price',
  );
  String ownedBikeValueFirst(String mileage) => _text(
    'Com $mileage. A partir de agora diz-lhe todos os meses quanto mudou.',
    'At $mileage. From now on you\'ll hear each month how much it changed.',
  );
  String get ownedBikeValueFirstNoMileage => _text(
    'A partir de agora diz-lhe todos os meses quanto mudou.',
    'From now on you\'ll hear each month how much it changed.',
  );
  String ownedBikeValueSame(String month) => _text(
    'Mais ou menos o mesmo que em $month.',
    'About the same as in $month.',
  );
  String ownedBikeValueDown(String amount, String percent, String month) =>
      _text(
        'Menos $amount ($percent) do que em $month.',
        '$amount ($percent) less than in $month.',
      );
  String ownedBikeValueUp(String amount, String percent, String month) => _text(
    'Mais $amount ($percent) do que em $month.',
    '$amount ($percent) more than in $month.',
  );
  String get ownedBikeOdometerReminder => _text(
    'Atualize os km em "A minha mota" para o valor e as manutenções '
        'seguirem a sua mota.',
    'Update the km in "My bike" so the value and the services follow '
        'your bike.',
  );

  /// "outubro" / "October".
  String monthName(int month) => switch (this) {
    .portuguese => const [
      'janeiro',
      'fevereiro',
      'março',
      'abril',
      'maio',
      'junho',
      'julho',
      'agosto',
      'setembro',
      'outubro',
      'novembro',
      'dezembro',
    ][month - 1],
    .english => const [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ][month - 1],
  };

  /// "2,4 %" / "2.4%", one decimal.
  String percent(double value) {
    final text = value.toStringAsFixed(1);
    return _text('${text.replaceAll('.', ',')} %', '$text%');
  }

  String number(int value) {
    final digits = value.abs().toString();
    final out = StringBuffer(value < 0 ? '-' : '');
    final separator = _text(' ', ',');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(separator);
      out.write(digits[i]);
    }
    return out.toString();
  }

  String currency(num value) {
    final rounded = value.round();
    return _text(
      '${number(rounded)} €',
      '${rounded < 0 ? '-' : ''}€${number(rounded.abs())}',
    );
  }
}
