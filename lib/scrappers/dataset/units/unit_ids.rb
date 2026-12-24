# frozen_string_literal: true

require 'scrappers/dataset/collection'

module Scrappers
  class Dataset < Base
    class Units < Collection
      module UnitIds
        INT_ID_ANNIVERSARY_MARTH = 1235

        INT_ID_D_ELINCIA = 1303
        INT_ID_D_SIGURD = 1366

        INT_ID_H_B_IKE = 1315
        INT_ID_H_B_LYN = 1316
        INT_ID_H_B_CELICA = 1348
        INT_ID_H_B_HECTOR = 1349
        INT_ID_H_B_ALM = 1383
        INT_ID_H_B_MICAIAH = 1384
        INT_ID_H_B_DIMITRI = 1425
        INT_ID_H_B_EDELGARD = 1426

        INT_IDS_OF_FOCUS_ONLY_UNITS = [
          INT_ID_ANNIVERSARY_MARTH,

          INT_ID_D_ELINCIA,
          INT_ID_D_SIGURD,

          INT_ID_H_B_IKE,
          INT_ID_H_B_LYN,
          INT_ID_H_B_CELICA,
          INT_ID_H_B_HECTOR,
          INT_ID_H_B_ALM,
          INT_ID_H_B_MICAIAH,
          INT_ID_H_B_DIMITRI,
          INT_ID_H_B_EDELGARD,
        ].freeze

        INT_ID_NY_CORRIN_M = 200

        INT_ID_MARISA = 212
        INT_ID_GEROME = 228
        INT_ID_FINN = 238
        INT_ID_CANAS = 258
        INT_ID_ETHLYN = 288
        INT_ID_AZURA_YOUNG = 312
        INT_ID_SIGRUN = 415
        INT_ID_BRUNNYA = 452
        INT_ID_ITSUKI = 480
        INT_IDS_OF_TT_UNITS_WITHOUT_THEME = [
          INT_ID_MARISA,
          INT_ID_GEROME,
          INT_ID_FINN,
          INT_ID_CANAS,
          INT_ID_ETHLYN,
          INT_ID_AZURA_YOUNG,
          INT_ID_SIGRUN,
          INT_ID_BRUNNYA,
          INT_ID_ITSUKI,
        ].freeze

        INT_ID_CAMILLA_ADRIFT = 308
        INT_ID_CORRIN_M_ADRIFT = 309
        INT_ID_CORRIN_F_ADRIFT = 310

        INT_ID_EIRIKA_TOME = 209
        INT_ID_CHROM_CAV = 225
        INT_ID_REINHARDT_SWORD = 234
        INT_ID_OLWEN_GREEN = 235
        INT_ID_HINOKA_BOW = 240
        INT_ID_NINO_FLYING = 255
        INT_ID_OLIVIA_FLYING = 269

        INT_ID_MARTH_FE13 = 136
        INT_ID_ANNA_FE13 = 527
        INT_ID_SELENA_FE8 = 596
        # INT_ID_HILDA_FE16 = 409
        INT_ID_HILDA_FE4 = 797
        # INT_ID_ARTHUR_FE14 = 52
        INT_ID_ARTHUR_FE4 = 795

        INT_ID_CATRIA_SOV = 434
        INT_ID_PALLA_SOV = 667
        INT_ID_EST_SOV = 829

        INT_ID_SEIDR_MYTHIC = 1419

        INT_ID_TIKI_A = 95
        INT_ID_TIKI_A_SU = 146
        INT_ID_TIKI_A_B = 841
        INT_ID_TIKI_A_BR = 950
        INT_ID_TIKI_A_M = 1351
        INT_IDS_OF_ADULTS = [
          INT_ID_TIKI_A,
          INT_ID_TIKI_A_SU,
          INT_ID_TIKI_A_B,
          INT_ID_TIKI_A_BR,
          INT_ID_TIKI_A_M,
        ].freeze

        INT_ID_AZURA_Y = 312
        INT_ID_TIKI_Y = 94
        INT_ID_TIKI_Y_SU = 267
        INT_ID_TIKI_Y_L = 297
        INT_ID_TIKI_Y_H = 571
        INT_ID_TIKI_Y_AS = 874
        INT_ID_TIKI_Y_AT = 1230
        INT_ID_TIKI_Y_F = 372
        INT_IDS_OF_YOUNGS = [
          INT_ID_AZURA_Y,
          INT_ID_TIKI_Y,
          INT_ID_TIKI_Y_SU,
          INT_ID_TIKI_Y_L,
          INT_ID_TIKI_Y_H,
          INT_ID_TIKI_Y_AS,
          INT_ID_TIKI_Y_AT,
          INT_ID_TIKI_Y_F,
        ].freeze
      end
    end
  end
end
