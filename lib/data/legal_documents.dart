/// 法律文书数据模型：《用户协议》《隐私政策》。
/// 内容、主体联系方式与更新时间以后台后端配置为准，App 端拉取展示；
/// 后端不可达时回退到本文件内置的兜底文本，保证协议页不空白。
/// 正式上架前建议由法务/律师复核。
library;

/// 空值安全转字符串。
String _str(Object? v) => v == null ? '' : '$v';

/// 协议主体（营业执照信息 + 后台可配置的联系方式）。
class LegalParty {
  final String company;
  final String creditCode;
  final String address;
  final String phone;
  final String email;

  const LegalParty({
    required this.company,
    required this.creditCode,
    required this.address,
    this.phone = '',
    this.email = '',
  });

  factory LegalParty.fromJson(Map<String, dynamic> j) => LegalParty(
    company: _str(j['company']),
    creditCode: _str(j['creditCode']),
    address: _str(j['address']),
    phone: _str(j['phone']),
    email: _str(j['email']),
  );
}

/// 单个章节：标题 + 正文段落（段落逐条展示）。
class LegalSection {
  final String title;
  final List<String> paragraphs;

  const LegalSection({required this.title, required this.paragraphs});

  factory LegalSection.fromJson(Map<String, dynamic> j) {
    final raw = (j['paragraphs'] as List?) ?? [];
    return LegalSection(
      title: _str(j['title']),
      paragraphs: raw.map((e) => _str(e)).toList(),
    );
  }
}

/// 一份协议文档。
class LegalDoc {
  /// `user` / `privacy`
  final String key;
  final String title;
  final String intro;
  final String effectiveDate;
  final String version;
  final String updatedAt;
  final String updatedBy;
  final List<LegalSection> sections;

  const LegalDoc({
    required this.key,
    required this.title,
    this.intro = '',
    this.effectiveDate = '',
    this.version = '',
    this.updatedAt = '',
    this.updatedBy = '',
    required this.sections,
  });

  factory LegalDoc.fromJson(String key, Map<String, dynamic> j) {
    final raw = (j['sections'] as List?) ?? [];
    return LegalDoc(
      key: key,
      title: _str(j['title']),
      intro: _str(j['intro']),
      effectiveDate: _str(j['effectiveDate']),
      version: _str(j['version']),
      updatedAt: _str(j['updatedAt']),
      updatedBy: _str(j['updatedBy']),
      sections: raw
          .map((e) => LegalSection.fromJson((e as Map<String, dynamic>)))
          .toList(),
    );
  }
}

class LegalDocuments {
  LegalDocuments._();

  /// 兜底主体（后端未返回联系方式时使用）。
  static const LegalParty fallbackParty = LegalParty(
    company: '福州禾风行远科技有限公司',
    creditCode: '91350111MA8UDEL873',
    address: '福建省福州市鼓楼区五一路北 42 号福建省工艺美术大楼六层',
    phone: '',
    email: 'contact@hefengspeak.com',
  );

  /// 用户协议（离线兜底）。
  static const LegalDoc fallbackUser = LegalDoc(
    key: 'user',
    title: '用户协议',
    effectiveDate: '2026 年 12 月 13 日',
    sections: [
      LegalSection(
        title: '一、协议的接受与变更',
        paragraphs: [
          '欢迎使用「禾风每日一说」（以下简称“本 App”）。本协议由您与本 App 运营主体福州禾风行远科技有限公司（统一社会信用代码 91350111MA8UDEL873，以下简称“我们”）共同订立。',
          '您注册、登录或使用本 App 的服务，即视为您已阅读并同意本协议及《隐私政策》的全部内容。若您不同意本协议任何条款，请勿注册或使用本 App。',
          '我们可能根据法律法规及产品调整修订本协议，更新后的协议将在本 App 内公示。若您在协议更新后继续使用相关服务，即视为接受修订后的协议；如您不同意，可停止使用相关服务或注销账号。',
        ],
      ),
      LegalSection(
        title: '二、服务内容',
        paragraphs: [
          '本 App 面向个人表达与口才训练场景，提供包括但不限于：金句与范文跟读、临场模拟练习、视频体态与表情训练、AI 发音与表达评测、训练记录与成长统计、素材与案例学习，以及部分会员专属权益。',
          '本 App 的 AI 评测结果、改进建议与成长数据仅供您练习参考，不构成任何专业资质、成绩或职业方面的承诺。',
          '我们有权根据运营需要，对服务内容、功能入口、权益范围进行新增、调整或下线，并以 App 内公示为准。',
        ],
      ),
      LegalSection(
        title: '三、账号注册与使用',
        paragraphs: [
          '您可使用手机号 + 短信验证码登录，未注册的手机号验证通过后自动开通账号；也可使用账号（手机号或用户名）与密码登录；未登录状态下，本 App 将按本机设备标识为您保留本地练习记录。',
          '您应提供真实、准确的注册信息，并妥善保管账号与密码。因您主动泄露、保管不善或授权他人使用导致的损失，由您自行承担；发现账号被盗用或存在安全风险的，应及时通知我们。',
          '您不得将账号转让、出借、出租给他人使用。账号下的全部操作行为，视为您本人的行为。',
        ],
      ),
      LegalSection(
        title: '四、用户行为规范',
        paragraphs: [
          '您在使用本 App 时，不得利用本 App 制作、上传、传播违反法律法规、公序良俗或侵犯他人合法权益的内容，不得上传违法音视频、骚扰信息或他人隐私信息。',
          '您不得从事下列行为：干扰、破坏本 App 正常运行；反向工程、反编译、反汇编或以其他方式试图获取程序源代码；绕过或删除权益、次数、版权等限制；抓取、复制、倒卖本 App 的素材、范读音频与评测结果；冒充他人或冒用他人身份。',
          '如您违反上述规范，我们有权视情节采取提醒、限制功能、暂停或封禁账号等措施，并保留依法追究责任的权利。',
        ],
      ),
      LegalSection(
        title: '五、会员与付费',
        paragraphs: [
          '本 App 部分功能与素材为会员专属权益，具体套餐档位、价格、次数与权益范围以会员中心页面及订单页面公示为准。',
          '会员为周期订阅，开通后默认自动续费；您可在微信支付、支付宝等支付渠道，或 Apple ID 订阅管理中随时关闭自动续费。关闭后当前已开通周期的权益仍然有效，到期不再扣费、不再自动续费。',
          '会员属于虚拟数字服务，已开通或已使用的会员周期不予退费，法律法规及对应平台规则另有规定的除外。已支付但未开通权益、重复或错误扣款、系统故障未履约、未成年人未经监护人同意充值等情形，可凭订单号、支付渠道与账号信息联系客服核实后按规则处理；通过 Apple App Store 内购完成的订阅，退款以 Apple 审核裁决为准。',
        ],
      ),
      LegalSection(
        title: '六、知识产权',
        paragraphs: [
          '本 App 内的界面设计、程序代码、金句与范文、案例、范读音频、评测规则与报告样式等内容，其知识产权归我们或相应权利人所有，未经书面许可，您不得擅自使用、复制、修改或对外传播。',
          '您在练习过程中上传的录音、录像等内容，其财产权益归您所有；为提供训练、评测、记录保存与服务改进之必要，您授权我们在相应范围内使用该等内容。',
        ],
      ),
      LegalSection(
        title: '七、服务中断与免责',
        paragraphs: [
          '因网络故障、设备损坏、系统维护升级、电力或通信中断、第三方服务（含语音技术服务商）故障等原因导致服务中断或数据异常的，我们将尽力及时处理，但在法律允许范围内不承担由此产生的间接损失。',
          '本 App 依赖您的设备与网络环境运行，您应自行确保设备安全、录音录像环境正常。',
        ],
      ),
      LegalSection(
        title: '八、个人信息保护',
        paragraphs: [
          '我们重视您的个人信息保护，关于我们收集、使用、存储、共享您个人信息的具体规则，请参阅本 App 内《隐私政策》。',
        ],
      ),
      LegalSection(
        title: '九、法律适用与争议解决',
        paragraphs: [
          '本协议的订立、执行与解释适用中华人民共和国大陆地区法律。',
          '因本协议或使用本 App 产生的争议，双方应先友好协商解决；协商不成的，任何一方均可向运营主体住所地有管辖权的人民法院提起诉讼。',
        ],
      ),
      LegalSection(
        title: '十、联系我们',
        paragraphs: [
          '运营主体：福州禾风行远科技有限公司',
          '统一社会信用代码：91350111MA8UDEL873',
          '地址：福建省福州市鼓楼区五一路北 42 号福建省工艺美术大楼六层',
          '联系邮箱：contact@hefengspeak.com（咨询可另用 info@hefengspeak.com）',
          '如您对本协议有疑问、意见或建议，可通过上述邮箱或 App 内反馈渠道联系我们，或邮寄至上述地址。',
        ],
      ),
    ],
  );

  /// 隐私政策（离线兜底）。
  static const LegalDoc fallbackPrivacy = LegalDoc(
    key: 'privacy',
    title: '隐私政策',
    effectiveDate: '2026 年 12 月 13 日',
    sections: [
      LegalSection(
        title: '一、引言与适用范围',
        paragraphs: [
          '福州禾风行远科技有限公司（以下简称“我们”）深知个人信息对您的重要性，并会尽全力保护您的个人信息安全。本政策说明我们在您使用「禾风每日一说」（以下简称“本 App”）时，如何收集、使用、存储、共享和保护您的个人信息，以及您享有的相关权利。',
          '本政策适用于本 App 提供的跟读练习、临场模拟、视频体态训练、AI 评测、素材学习、账号与会员等功能。请您在使用前仔细阅读并充分理解本政策全部内容。',
        ],
      ),
      LegalSection(
        title: '二、我们收集的信息',
        paragraphs: [
          '1. 账号信息：当您注册或登录时，我们收集您填写的账号（手机号或用户名）、密码、昵称（可选）。密码经加密后存储，我们不会向您展示明文密码；手机号用于接收短信验证码，完成验证码登录、账号注册与找回密码，验证码仅用于本次身份校验，不另作他用。',
          '2. 录音信息：当您进行朗读或口语练习时，App 会通过麦克风采集您的朗读音频，用于语音评测、语音转写与改进建议生成。',
          '3. 视频与图像信息：视频训练时，App 调用相机录制演讲画面。体态、表情、眼神等分析在您本机设备上完成，原始录像不上传至我们的服务器；您也可能通过相册选择相关图片用于练习。',
          '4. 设备与日志信息：为完成账号识别、记录同步、故障排查与额度统计，我们会收集设备标识、设备型号、操作系统版本、App 版本、网络状态、操作与崩溃日志等信息。',
          '5. 训练与收藏数据：包括您的练习录音、评测记录、收藏内容、成长与统计数据，用于在本机保存及登录后跨设备同步。',
          '6. 订单信息：开通会员时，收集套餐档位、订单编号等信息，用于订单与权益状态管理。',
        ],
      ),
      LegalSection(
        title: '三、信息使用目的',
        paragraphs: [
          '我们收集的信息仅用于下列目的：',
          '（1）提供录音、录像与 AI 评测、转写、打分与改进建议等核心训练服务；',
          '（2）注册登录、账号识别、训练记录与收藏的本地保存及跨设备同步；',
          '（3）会员权益与订单状态管理、额度统计；',
          '（4）保障账号与服务安全，识别、防范作弊、攻击或其他安全风险；',
          '（5）排查故障、改进产品体验，以及响应您的客服与反馈请求。',
          '我们不会将您的个人信息用于上述目的之外的其他用途；如需扩展使用范围，将另行告知并取得您的同意。',
        ],
      ),
      LegalSection(
        title: '四、信息存储与保护',
        paragraphs: [
          '我们在中华人民共和国境内收集和产生的个人信息，存储于境内服务器。',
          '我们仅在实现本政策所述目的所必需的期限内保留您的个人信息；超出保留期限后，我们将依法删除或匿名化处理。',
          '我们采用加密传输、访问控制、权限最小化等措施保护您的信息，防止信息遭到未经授权的访问、泄露、篡改或丢失。',
          '视频体态分析在您本机完成、原始录像不出设备；录音与评测结果按服务目的存储于服务器或本机缓存，您可在设置中清理缓存。',
        ],
      ),
      LegalSection(
        title: '五、信息共享、转让与公开披露',
        paragraphs: [
          '我们不会向任何第三方出售您的个人信息。',
          '为完成语音评测、语音识别与语音合成等处理，您的录音内容会发送至我方服务器，由我们调用合作的语音技术服务商（包括但不限于语音评测、语音识别、语音合成类服务商）在必要范围内处理。我们仅提供完成服务所必需的信息，并要求其依法履行保护义务。',
          '仅在下列情形下，我们可能依法共享、转让或公开披露您的个人信息：取得您的明确同意；根据法律法规、司法机关或行政机关的强制性要求；为保护我们、您或他人的合法权益所必需；与本政策所述目的直接相关且已履行告知义务。',
        ],
      ),
      LegalSection(
        title: '六、权限说明',
        paragraphs: [
          '麦克风权限：用于录制朗读音频并进行语音评测。您拒绝开启时，将无法使用录音相关训练，但不影响浏览素材等其他功能。',
          '相机权限：用于视频训练时录制画面并在本机进行体态、表情分析。',
          '相册权限：用于选择或保存训练相关的图片、视频素材。',
          '本地存储：用于在本机缓存录音、范读音频与训练记录。您可在系统设置中管理相关权限，或在 App 内清理缓存。',
        ],
      ),
      LegalSection(
        title: '七、您的权利',
        paragraphs: [
          '按照相关法律法规，您对自己的个人信息享有以下权利：',
          '（1）查询、更正您的账号资料与训练记录；',
          '（2）删除您的录音、录像、收藏等信息；',
          '（3）撤回对某项信息处理的同意，撤回不影响撤回前基于同意已进行的处理；',
          '（4）注销您的账号；',
          '（5）依法获取您的个人信息副本。',
          '您可通过 App 内相关功能或联系我们行使上述权利。我们将在法律法规规定的期限内响应您的请求。',
        ],
      ),
      LegalSection(
        title: '八、未成年人保护',
        paragraphs: [
          '本 App 主要面向成年人使用。若您未满 14 周岁，请在监护人陪同与同意下使用本 App，并在监护人指导下阅读本政策。',
          '我们不主动收集未成年人的个人信息；如发现我们在未事先取得监护人同意的情况下收集了未成年人个人信息，将尽快删除相关信息。',
        ],
      ),
      LegalSection(
        title: '九、政策更新',
        paragraphs: [
          '我们可能适时修订本政策。政策更新后，我们会在 App 内以适当方式公示。对于重大变更（如处理目的、信息类型、共享范围发生实质变化），我们将依法另行征得您的同意。',
        ],
      ),
      LegalSection(
        title: '十、联系我们',
        paragraphs: [
          '运营主体：福州禾风行远科技有限公司',
          '统一社会信用代码：91350111MA8UDEL873',
          '地址：福建省福州市鼓楼区五一路北 42 号福建省工艺美术大楼六层',
          '联系邮箱：contact@hefengspeak.com（咨询可另用 info@hefengspeak.com）',
          '如您对本政策或个人信息保护有任何疑问、意见或投诉，可通过上述邮箱或 App 内反馈渠道联系我们，或邮寄至上述地址。',
        ],
      ),
    ],
  );

  /// 按 key 返回兜底文档；未命中返回用户协议。
  static LegalDoc fallback(String? key) {
    return key == 'privacy' ? fallbackPrivacy : fallbackUser;
  }
}
