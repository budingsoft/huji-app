import potUnitTest from './Pot.test';
import recordUnitTest from './Record.test';
import userUnitTest from './User.test';
import storageUnitTest from './Storage.test';
import knowledgeUnitTest from './Knowledge.test';
import utilsUnitTest from './Utils.test';

export default function testsuite() {
  potUnitTest();
  recordUnitTest();
  userUnitTest();
  storageUnitTest();
  knowledgeUnitTest();
  utilsUnitTest();
}
