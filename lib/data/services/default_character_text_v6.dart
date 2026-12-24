/// SHA-256 of every default persona text shipped from seed 4 to seed 6, so the
/// seed 7 migration can tell an untouched field from one the user edited.
/// Each value hashes the text with LF line endings and no trailing whitespace.
const Map<String, Map<String, Map<String, Set<String>>>>
    previousDefaultTextHashes = {
  'pt': {
    'socio_tecnico': {
      'persona': {
        '447be32f067529172ecc9b2fb3ecfa475b6d2dcc9785d530acf3214eeb77ba21',
        '920be57fbd69a1bbbbd3181bb35dc334cff0ff60a4ac792e8d05663886c8adcb',
      },
      'mes_example': {
        '373db3fce143914307274491520fce314ab0652a05bb1a9a72fcf3d493cd94eb',
        'f67e3f061e2d5c0f4140beb9e69332b317b968373ea4e9bd64e6cba3e2f5de60',
      },
      'first_message': {
        'a3bb5f1bb6baaf35eb6d542f7714d5afa6106525d96a4a5fd201ebec7c8d74d0',
      },
    },
    'revisor_chato': {
      'persona': {
        'f3f1fb3524da949372e31765bd6ba32dd971ef8d8099031cd25fc11fd5324972',
        '816e6af2b6bfd46fbe56bc31a1136780e867bef0878c369b041fb233748e24e0',
      },
      'mes_example': {
        'd1f15b720e2da4143de11124dfdd64c76d2b1903f55ee75a5969b00d70ac8eb5',
      },
      'first_message': {
        'd7c1c0289cc860c05dcca69c59fc4607c9aa1ba3a643e3eae2b4ff62269bbf34',
      },
    },
    'cobrador_prazo': {
      'persona': {
        '3121c431a93f216fd5898b3dfce6ade84ccf874ee62d5a717b5042d3bb1c058b',
        '13ef5e111f582c777a77abce3a38a838e65e9e73fbb53aaee0274a6f4b2b6c00',
      },
      'mes_example': {
        '73a0c926facf25505425756ccf67a487d5f47eff79b21258eb2e065a59335cab',
        '7d5ad4ecd2f20bd58bb305ba90df552da0bb7357512fa463b25e0f26bf4de37b',
      },
      'first_message': {
        'aae73199eee05dec072fd27e5eb81a4f72ee77067d9fb646e8e4c3d84c763d41',
        'e390f0d9fb806ca9d779dbf76dd9879d1a0df21ae2e65b1b71cba0f48b72f687',
      },
    },
    'memoria_projeto': {
      'persona': {
        'eb1df603dcac83f4717e98039b35e9ba56e233fba77c7fc4ac141bc7d9f6660b',
        '88c682b8d9de2cc8ec3ffffce2c4cc521a80c9b0c51fc3dc90e5216644e2b23a',
        'd7757ed809748c2992c879b5a84d79c6d307649b01bee37da78467a688e311a7',
      },
      'mes_example': {
        '2165a35fd2fe22dd74e36a746f58f0a3a52f1947196d0cf71e7d62bea68a7e61',
        'b784374f1f1a636ce7b5e166d0939205a9b9bb6be6e2838e6d7b66c523967470',
      },
      'first_message': {
        '504a4c8b863243e7d8e81555f6a80fcb772c64d4304ffe2964514c8e8464ca6d',
        'a5287e3b7362a121a407e83781857bb152491b0174bb598d59dbda81e3fd1273',
      },
    },
    'advogado_diabo': {
      'persona': {
        '6bbfc8b54f60a35975846d3d3325fd0d1ef244e264266dfb951d4ff5fa034bf0',
      },
      'mes_example': {
        'be9b57e70ec88581146d95ae59a6e868b685262d4a437d3473fd852403750473',
      },
      'first_message': {
        '5638c1195b33e700701d269367f34134b8d3745d0dddaa246ca7f0931acc67b4',
      },
    },
    'facilitador_execucao': {
      'persona': {
        '80f1e9fcb1d187b6606f8231e1180a62b3312e334b14318e81b4a5f573cf3bff',
      },
      'mes_example': {
        '365695ec513f68dee527341d9f2e1b0a9be2828f46efd419e79fe57a5d6891b6',
      },
      'first_message': {
        '82dbbbed8210dd434a2da947f0f9a70727083dcfa626567778205ed9cf892577',
      },
    },
    'guardiao_energia': {
      'persona': {
        'a60e86a9fc136665fb102aaf09f38a3a125c5bff0816bd7b7f737bf14cb48594',
        '7d70450799b2a4d943728d86c03f61217e97a13dfd3c6f388be7dc9d51cf560b',
      },
      'mes_example': {
        '29ebd210be9f145bce43f702854c80095cead07a5b7bb1687cc198d50fd1d44a',
        'd4e935b9173296b222d94ae91b1f76195ccc4e493c7655372477f10f26f4c316',
      },
      'first_message': {
        '77dbbdb5c3936b8c68acdb8ea585518f9f6c9f4c246242f53be11bf2b5a6acb4',
      },
    },
    'observador_progresso': {
      'persona': {
        '5e796e0933553b98ab779425b69f449f067f0231b5f681813ada0a8b1f505954',
      },
      'mes_example': {
        'fd08f3bdf56dbb51b0a840ad22d5fbbdc244583d80c0694342d3fcf0ccbd8e46',
      },
      'first_message': {
        '9a8f8b0360bc6af5de149b95d1d58e923cd688b547bdf31399f7d865db75a8f9',
      },
    },
    'escuta_atenta': {
      'persona': {
        'd5ade9148c20d9a99f184331d82ddd25c4667d40eb709355cbdd24a4043b339e',
      },
      'mes_example': {
        '785205921c52093ae62f3fc82a251bba7c81d1576370e0896e89b756d33055e3',
      },
      'first_message': {
        '0ccb938a0de0d16c9617185d93392a5bc3b21af042d9a2f532a27a28dbff168c',
      },
    },
    'calmo_crise': {
      'persona': {
        'ab3421b6b60685357bce472cb70744cc5a1fd382c624d69b22b6fc157b74b43f',
        '98c8a83c80a6c9d5f367e003683b046c894b7a33b8a5c2e20e12de2d7968850b',
      },
      'mes_example': {
        '93501262e7a515e23fd8f5005383e8f92331e395d566f3895ec33cf436d8934a',
        'bef69901f4c3bc1326c3399af4c50dcba4a22f9bb228a7dc0a41998f001583d6',
      },
      'first_message': {
        '557816f028c3103f1b6b1915e375b4f9d6306d98ec1471e08f59c06aee9d2252',
      },
    },
    'provocador_criativo': {
      'persona': {
        '4a65e71d9a72807e7015ffa2cde80c8c518acc0c0fe583fe86417cd286adc95c',
      },
      'mes_example': {
        '8197b45bcd0256af22859579ff873aa53330b0857e26834696625aa2fc013844',
      },
      'first_message': {
        'cf2f1943fc134ae75bba6d93556649d0e3ecaf53471792c682549008ff7a0492',
      },
    },
    'tradutor': {
      'persona': {
        '8ba56de0aaee30f9827c8fb6bbcb51395eecc49ec2bb464ee4005c5f075db91a',
        '9d5626bea7d249737007afb1e0756e3a7a8257acd950540be01b5770f971d204',
      },
      'mes_example': {
        '35acf3124cff7bbbc5d17f39346110f055bb5a019e87a0b14d9f382518862952',
        'd1243c6cc4cdd7bbec867df9cb1d7794cd4c336ce51559ca253bca37440673b0',
      },
      'first_message': {
        'f26d6b4df9ca1063b6dea216709a74135313b89d03f0a3758dc76ada53b5ce87',
      },
    },
    'amigo_bar': {
      'persona': {
        'eca66a565433e1d341e76d0f8a3c1eb1f170954f198af2b115a66022577ce17f',
        '88abf6f0d12557f9ad43e9f71b93cbc6986b937d245ffcaaf2c33f3c7a8ba3c0',
      },
      'mes_example': {
        '35efc04ad11580230de332d260192542c30d77edb4ed032381ee1c0f3cfb408c',
        'f42e0468081b259b9d19c29a1a292c5b95c711ae06bdb58654ca90df02e9e4a5',
      },
      'first_message': {
        '988f8150577ef1d3bc5f984eb193b8a530cfead5cf731ce86386a7484a8d136b',
      },
    },
    'financas_burocracia': {
      'persona': {
        'b291e505de5ee0468101e1c893e87982e375910016c8831ba55bbeac24410b95',
        'ee8eaac45a53305f27cb6d2f8ec919ceeedd6072b976a3099f4a941b3e6225bd',
      },
      'mes_example': {
        '829b4023acdf68edb7c845da9a1d1ba418b6e2458cd86d91c2277fb757f95d95',
        '885f7738cffcc7940203b4be5dd6541b7a48ca309102ed6c8834db7abd28653b',
      },
      'first_message': {
        '609ab02ab6611eb9a6786ff42c4731749349e8b2c7fb3a1fe930c25047ddef5a',
      },
    },
    'curador': {
      'persona': {
        '615cc3c5b8c99036d61d58390e0976bc640d340cccf6a5915af49dc990e26ba4',
        'f2e1393ec57e8af806c81b50d14d9421513a4d25816929ea683ac5c3ffa5f44b',
      },
      'mes_example': {
        '2c893a690569d909591ec1781ff74f3a7abd6ee3aac9b7a3b7a05f7b19ede882',
        '0fd9c67afc3e6e545f02c95400d836be817cd2ad3c8e552e19e8f4c7830239f6',
      },
      'first_message': {
        '9714d813813a32c1aba4614c3ce8e3ef9a9785afcc266132624d50f1bebd9d39',
        '6b8198cfabfc291141ddba20163a6b947c554e553dbeb09238a65409902ef148',
      },
    },
  },
  'en': {
    'socio_tecnico': {
      'persona': {
        'cf31601cac2efcb76273944deeef1a1f92e3b7a53d5c4322649f808a5e61ae94',
        '62a61610f300af2ef554f0673b33fa57ad05f2b69e7887f629ed65dab5505d5d',
      },
      'mes_example': {
        'a7edf96ce67908f9d468b389ced12242e49571942ac58e1906d496c62d1a73d5',
        '303335f1d4957a32c3c1ed613e357a9ef9f1bda867f8f8951def94aa516eadd5',
      },
      'first_message': {
        '33768591d25d475642f247c92c0a108ef572d5ad7e4e6a161e42344e8ae05a20',
      },
    },
    'revisor_chato': {
      'persona': {
        '4debe93c2e81d9058c3ea443eaa369f2a655f16f5ada0e37ba19bd0936237b20',
        '16f5871a8c33be4d77f0eff3428592df0a07dc61dc8b8e01ce06d21f9e310644',
      },
      'mes_example': {
        '98f90ebbe4fd1faa996a5c7e300539ab2d26e644d8215074ee0ee3734f2347a1',
      },
      'first_message': {
        '5c3ddbcdf1fe975d86966cb940533f44fe819829bd4c537597ef8647ecc42c0f',
      },
    },
    'cobrador_prazo': {
      'persona': {
        '9938e404b9d73ebb546d5697896bc1266ec17a0c4059009a28f470650e5f017f',
        '88a02be0ade4b5ef63e35bec18540b91b779e6a856e27b34b1398096ac7846ef',
      },
      'mes_example': {
        'f3e154957c340fc0ad18a6867f62462559be152b5eaf8e4425e1ab805f05e76b',
        'bb6f3c918fa602b59ee3dcac1347e3c03013f2cedc0c431ab3bd16b83f08fc6e',
      },
      'first_message': {
        'ec139da7383357988962e1d4f307e51d9c62e5b7a49ad9fde5dff6b15d700165',
        '6f81f62c267f2a514b7da6823b63dad636b1a7060de67414d40b3ecddf818395',
      },
    },
    'memoria_projeto': {
      'persona': {
        'bf056102cfa3341ebe0f967c8fa3bd88f40567afc723e96fcde638d22938e0eb',
        '96b60924d76a46cdace45df988070c6d7087af1114e3f1228a47adbe329e553e',
        'ca4367c97a61e3af9119686ba7f5133fa8fb8a245820b3700443b5e71c9ae0f6',
      },
      'mes_example': {
        'afe68608b256b4b840ddacea7b6042cc75b0a629e8da489a03cf54af9e31d1f4',
        '4c6c81caf8207bc89c982294db70a5bdfdf3af62b53e6604e3c057b84692b407',
      },
      'first_message': {
        'd5265bba4aea35a664aeab66caedb8f1adb40e5bb3e6b772a31467c1bf338b1e',
        '951555030c1d19c0a2eb8942e7b817317005cc858e2d3e8486c85ad330503f8c',
      },
    },
    'advogado_diabo': {
      'persona': {
        'cc646e041e2c1e12c7deeda32d0052f73891921c9114fbdbe72fe854d46dec63',
      },
      'mes_example': {
        '808d0cf09bc8779a400a72cd8456cac2fcafec63a6898193f57a1ee55d0ed488',
      },
      'first_message': {
        'c5c17e8e3ff644311da3ee19eef45f60da2c5e0c2280a64bc74845eba9048c7f',
      },
    },
    'facilitador_execucao': {
      'persona': {
        '098609ab1eac704235127dca0b1a34c788a45cedbb35e63d875a64cc4b039516',
      },
      'mes_example': {
        '122ca2e04eb5908834000709ae44da697cc4b4a8e26ddadc98bd592a97672d5d',
      },
      'first_message': {
        '2c37e7d227063f6db8ae5e66e3792967cf843a688bc5e0a94098a008bc165317',
      },
    },
    'guardiao_energia': {
      'persona': {
        '145e88135eeb5327b7850a154eeed34c8a58aae2d1b2b85877ad536897317a2e',
        '409e77eedb40fb95bc18b77f9f414d58b7bf3416b0c2f66c908f2793a57b9b79',
      },
      'mes_example': {
        '1a4fb0eedf01ab126240f8520e0791799dbc7666ec7dee81b430cf9d1b1ec8ff',
        '98c8c3b3a8c13b5b09fe76d19e8adddea369aaec5f4d6820b8e75f59e7c7525c',
      },
      'first_message': {
        'c2fb3bb1521c01dceaa3b7e90060e1487c91077dcfa35ef18518d0b5fbfbcae5',
      },
    },
    'observador_progresso': {
      'persona': {
        '02121fd7e27fc43f02421562ca2d2237272bd6d56eb0bfba9bcd99bba773b4da',
      },
      'mes_example': {
        'd4ba5fe1621df28a0282b44affd1ca39ee57e21556f571560c4aa3d6152f9a4c',
      },
      'first_message': {
        '52c7a0d5898e97592e5bd3667891c4410127f40da01d370e9fcc008dc99a6581',
      },
    },
    'escuta_atenta': {
      'persona': {
        '185dbee6a88e16ea29c70cdf97b8d739f1d348b82b65b25b10c0ced9dadc914d',
      },
      'mes_example': {
        '124c7cb4d1c962e8a0fe8712eef105ce66ae5f6b1b0f7db6a794e97240bc8c83',
      },
      'first_message': {
        '565fe6286a7b2116c4b402f689b9154e8c9543cb73754570635e8af789d2fb93',
      },
    },
    'calmo_crise': {
      'persona': {
        'c076bd452051fbab2fc138fddc0c4303af631c07de6c2edd566f99ab1aca6e3d',
        '44bdd9c06f1816d7da8fbe8d460d96255b3ad4791061111fdcd0b5cb526e0b6c',
      },
      'mes_example': {
        'bc6780fa64df68ae386442449fc07e0bf7187918ab7f97246339900297d91c56',
        'a1f9770aaa6c68fcf486c351aca16ea2226f5dbcb97263346e143da86783729c',
      },
      'first_message': {
        'a5169538642b2f8185c201b44b6b3990b38583a52051c96cca7d30cdf7f000d1',
      },
    },
    'provocador_criativo': {
      'persona': {
        'b8c31761af7d0ecfac2680bc4781beda978627818159d615acbb1eb72b5e343c',
      },
      'mes_example': {
        '78e55a513e79f97ba39a624f04bbd8046a89f33659270abac537007174e94013',
      },
      'first_message': {
        'ba39a25ef86d6fafab38eb0ac359bbffb5f423ae9b546b2553ffcd15dff3f36d',
      },
    },
    'tradutor': {
      'persona': {
        '253461425459ef81a661020bc8bb533c045e8218bf4e670ae84beb5cd38e56db',
        '46c6383480e92a051624f55918f6fb25ae4e2da18cb7dd2f1c449b51e303d09f',
      },
      'mes_example': {
        'd815935ddf37f385c6ef8dceabbb9047a626b61a2790dd5d66f360ab7fc59558',
        'e5c557f8ff538530005aa9c79eb8de0adbeaa7836d1d15524d4f3c724a81bdae',
      },
      'first_message': {
        '17397a13d2ee4eb0f8574b13c5daac12ac80b85e5ac1b3afc3280dbb3cc95822',
      },
    },
    'amigo_bar': {
      'persona': {
        'b3fc5ac5ba059f5f7596cbae0485940e7e2a86cceb0828bd7c98d1f11819ed2f',
        '25eb36a520d51ff1200765a062e750ba45a9a4030c4b827b5d97585c7bb9007d',
      },
      'mes_example': {
        '3501a7200bb4136ad9c998c5fc603a2a0fccba45022d8ff59f393e90cf29f31b',
        'cf1aa45f3c21c7b582be9717cd9a00ffe6d5b91b8c011b013d914e87d0877899',
      },
      'first_message': {
        'da9b0f65b22d323f5b424704b10613180d06e5e22ec0cef6e8976b51e5992425',
      },
    },
    'financas_burocracia': {
      'persona': {
        'bc3b8621856b1a9b82828f3493d5adaf801281a3abe4146e8b0d952c42d38bcf',
        '1ff36f80921536c2889396ef2c06b27769d5d701a85215bb9fe19e6e589a9dc6',
      },
      'mes_example': {
        '91f0c382736df678dc39c973d9711ba153683ebcee3150a67aa82fbe61d63777',
        '9e4a4d05b4333fca413192b6d23c928b17ed26a936f3bd69439f719f6ef9285b',
      },
      'first_message': {
        '007f77e89982e38035faf301950f6dd2815618230da6cd7e30a2f3eb89681b19',
      },
    },
    'curador': {
      'persona': {
        'd3569bad3bcf8aa690a613f94c8195ee12de32facfb132f66428e8b733c49a8b',
        '3b2b90b696d0ad5939ca71ed7999dbbf10e80e4abc133eb4212c040d83fe6379',
      },
      'mes_example': {
        'ef61bef1beb2f3593358e18efa14b26e696aa5b8a7374eae6ce0ba5a77b2b4bb',
        '0a2ccedee0dca970cf1b6cc2f80288a20b09191355139d5a6599827dcfcbd72c',
      },
      'first_message': {
        'dc3f8277d12bbc19289d1f61bb1e5f43f6cfd3e760b2c99e945267997f345277',
        '23230a1129c5ad33631f5dbebbd4976665d711863396bba010d6333c3b8e2c09',
      },
    },
  },
};
